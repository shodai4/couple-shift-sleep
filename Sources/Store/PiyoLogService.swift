import Combine
import Foundation
import YoruBatonCore

/// 外部の育児記録データフィード（ぴよログ形式）を取りに行って、直近の記録をまとめる。
///
/// URL はパスワードと同じ扱いなのでキーチェーンに置き、画面には伏せて出す。
/// 取りに行くのは最短60秒に1回だけ。
@MainActor
final class PiyoLogService: ObservableObject {
    enum Status: Equatable {
        case notConfigured
        case idle
        case loading
        case loaded(Date)
        case throttled(Int)
        case failed(String)
    }

    @Published private(set) var feedURLString: String?
    @Published private(set) var summary: PiyoLogSummary?
    @Published private(set) var status: Status = .notConfigured
    @Published private(set) var lastFetchedAt: Date?
    @Published var message: String?

    private let urlAccount = "piyolog.feed.url"
    private let cacheKey = "piyolog.feed.cache"
    private let cacheTimeKey = "piyolog.feed.cache.at"
    private let attemptKey = "piyolog.feed.lastAttempt"
    private let defaults = UserDefaults.standard
    private var lastAttemptAt: Date?

    init() {
        let stored = KeychainStore.string(for: urlAccount)
        feedURLString = stored
        lastAttemptAt = defaults.object(forKey: attemptKey) as? Date
        lastFetchedAt = defaults.object(forKey: cacheTimeKey) as? Date
        if let data = defaults.data(forKey: cacheKey),
           let feed = try? PiyoLogFeed.decode(data) {
            summary = PiyoLogSummary.make(from: feed, now: Date())
        }
        status = stored == nil ? .notConfigured : .idle
    }

    // MARK: - 見せる値

    var isConfigured: Bool {
        feedURLString != nil
    }

    var maskedURL: String {
        guard let feedURLString else { return "未設定" }
        return PiyoLogFeedURL.masked(feedURLString)
    }

    var isLoading: Bool {
        status == .loading
    }

    var isSleeping: Bool {
        summary?.isSleeping ?? false
    }

    var lastUpdatedText: String? {
        guard let lastFetchedAt else { return nil }
        return TimeText.ago(lastFetchedAt, now: Date())
    }

    /// 状態の一行。画面の下に添える。
    var statusText: String {
        switch status {
        case .notConfigured:
            return "未設定"
        case .idle:
            if let lastUpdatedText { return "最終取得 \(lastUpdatedText)" }
            return "まだ取得していません"
        case .loading:
            return "取得しています…"
        case .loaded(let date):
            return "最終取得 \(TimeText.ago(date, now: Date()))"
        case .throttled(let seconds):
            return "あと\(seconds)秒で取り直せます"
        case .failed(let text):
            return text
        }
    }

    // MARK: - 設定

    /// URL を確かめてキーチェーンに保存する。形が違えば false。
    @discardableResult
    func save(_ raw: String) -> Bool {
        guard let url = PiyoLogFeedURL.validate(raw) else {
            message = "URLの形が違います。https://feed.piyolog.com/v1/feed/ で始まるURLを貼ってください。"
            return false
        }
        feedURLString = url.absoluteString
        KeychainStore.set(url.absoluteString, for: urlAccount)
        status = .idle
        message = nil
        return true
    }

    /// 保存したURLと、取ってきた記録を消す。
    func clear() {
        feedURLString = nil
        KeychainStore.remove(urlAccount)
        defaults.removeObject(forKey: cacheKey)
        defaults.removeObject(forKey: cacheTimeKey)
        defaults.removeObject(forKey: attemptKey)
        lastAttemptAt = nil
        lastFetchedAt = nil
        summary = nil
        status = .notConfigured
        message = "連携を解除しました"
    }

    // MARK: - 取得

    /// 取りに行く。60秒以内の連続は、そのまま待つ。
    func refresh(force: Bool = false) async {
        guard let text = feedURLString, let url = PiyoLogFeedURL.validate(text) else {
            status = .notConfigured
            return
        }
        let now = Date()
        if !force, !PiyoLogThrottle.canFetch(lastFetchedAt: lastAttemptAt, now: now) {
            status = .throttled(PiyoLogThrottle.remainingSeconds(lastFetchedAt: lastAttemptAt, now: now))
            return
        }
        lastAttemptAt = now
        defaults.set(now, forKey: attemptKey)
        status = .loading
        do {
            let feed = try await PiyoLogService.fetch(url: url)
            store(feed)
            status = .loaded(Date())
            message = nil
        } catch {
            let text = PiyoLogService.describe(error)
            status = .failed(text)
            message = text
        }
    }

    /// 画面を開いたとき用。新しいうちは取りに行かない。
    func refreshIfNeeded() async {
        guard isConfigured else { return }
        if isLoading { return }
        if let lastFetchedAt, Date().timeIntervalSince(lastFetchedAt) < PiyoLogThrottle.minimumInterval {
            return
        }
        await refresh()
    }

    /// 保存せずに、その場でつながるか確かめる。
    func testConnection(_ raw: String) async -> String {
        guard let url = PiyoLogFeedURL.validate(raw) else {
            return "URLの形が違います。https://feed.piyolog.com/v1/feed/ で始まるURLを貼ってください。"
        }
        do {
            let feed = try await PiyoLogService.fetch(url: url)
            let stamp = PiyoLogDate.stamp(feed.generatedAt)
            return "つながりました。記録 \(feed.records.count) 件（\(stamp) 生成）"
        } catch {
            return PiyoLogService.describe(error)
        }
    }

    // MARK: - 内部

    private func store(_ feed: PiyoLogFeed) {
        summary = PiyoLogSummary.make(from: feed, now: Date())
        if let data = try? feed.encoded() {
            defaults.set(data, forKey: cacheKey)
        }
        let now = Date()
        lastFetchedAt = now
        defaults.set(now, forKey: cacheTimeKey)
    }

    private static func fetch(url: URL) async throws -> PiyoLogFeed {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw PiyoLogClientError.network("応答を読めませんでした")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw PiyoLogClientError.network("サーバーが \(http.statusCode) を返しました")
        }
        let feed = try PiyoLogFeed.decode(data)
        guard feed.schemaVersion == 1 else {
            throw PiyoLogFeedError.unsupportedSchema(feed.schemaVersion)
        }
        return feed
    }

    static func describe(_ error: Error) -> String {
        if let feedError = error as? PiyoLogFeedError, let text = feedError.errorDescription {
            return text
        }
        if let clientError = error as? PiyoLogClientError, let text = clientError.errorDescription {
            return text
        }
        if error is DecodingError {
            return "データの形が想定と違いました。URLをもう一度確かめてください。"
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:
                return "ネットワークにつながっていません。"
            case .timedOut:
                return "取得に時間がかかりすぎました。"
            case .cannotFindHost, .cannotConnectToHost:
                return "サーバーにつながりませんでした。"
            default:
                return "取得できませんでした（\(urlError.code.rawValue)）。"
            }
        }
        return "取得できませんでした。"
    }
}

/// 取得のときに起きる、こちら側の不具合。
enum PiyoLogClientError: LocalizedError, Equatable {
    case network(String)

    var errorDescription: String? {
        switch self {
        case .network(let text):
            return text
        }
    }
}
