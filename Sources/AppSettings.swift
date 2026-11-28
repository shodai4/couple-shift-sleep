import Foundation
import YoruBatonCore

// MARK: - 設定

/// 画面から変えられる設定。
struct AppSettings: Codable, Equatable {
    /// この端末を使っている人。記録の書き手になる。
    var mySide: ShiftOwner
    var names: ParentNames
    var schedule: ShiftSchedule
    var notificationsEnabled: Bool
    /// 事前のお知らせ（分）。nil なら出さない。
    var preNoticeMinutes: Int?
    /// 開発・TestFlight で全機能を試すための切り替え。App Store 版では出さない。
    var proPreview: Bool
    /// 最初の設定（オンボーディング）を終えたか。
    var onboardingCompleted: Bool

    /// 呼び名を最後に変えた時刻。同期の突き合わせに使う。
    var namesUpdatedAt: Date
    /// シフトを最後に変えた時刻。
    var scheduleUpdatedAt: Date

    init(
        mySide: ShiftOwner = .first,
        names: ParentNames = .standard,
        schedule: ShiftSchedule = .standard,
        notificationsEnabled: Bool = false,
        preNoticeMinutes: Int? = 10,
        proPreview: Bool = false,
        onboardingCompleted: Bool = false,
        namesUpdatedAt: Date = Date(timeIntervalSince1970: 0),
        scheduleUpdatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.mySide = mySide == .second ? .second : .first
        self.names = names
        self.schedule = schedule
        self.notificationsEnabled = notificationsEnabled
        self.preNoticeMinutes = preNoticeMinutes
        self.proPreview = proPreview
        self.onboardingCompleted = onboardingCompleted
        self.namesUpdatedAt = namesUpdatedAt
        self.scheduleUpdatedAt = scheduleUpdatedAt
    }

    /// 以前の形の保存にも耐えるように、足りない項目は既定で埋める。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let side = try container.decodeIfPresent(String.self, forKey: .mySide) ?? ShiftOwner.first.rawValue
        mySide = ShiftOwner(rawValue: side) == .second ? .second : .first
        names = try container.decodeIfPresent(ParentNames.self, forKey: .names) ?? .standard
        schedule = (try container.decodeIfPresent(ShiftSchedule.self, forKey: .schedule) ?? .standard).normalized()
        notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? false
        preNoticeMinutes = try container.decodeIfPresent(Int.self, forKey: .preNoticeMinutes)
        proPreview = try container.decodeIfPresent(Bool.self, forKey: .proPreview) ?? false
        onboardingCompleted = try container.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? false
        namesUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .namesUpdatedAt) ?? Date(timeIntervalSince1970: 0)
        scheduleUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .scheduleUpdatedAt) ?? Date(timeIntervalSince1970: 0)
    }

    private enum CodingKeys: String, CodingKey {
        case mySide
        case names
        case schedule
        case notificationsEnabled
        case preNoticeMinutes
        case proPreview
        case onboardingCompleted
        case namesUpdatedAt
        case scheduleUpdatedAt
    }

    /// 事前のお知らせの選択肢（分）。
    static let preNoticeChoices: [Int] = [5, 10, 15, 30]
}

// MARK: - 端末に残す

/// 設定と記録を、App Group のなかの JSON に置く。
///
/// App Group が使えないとき（署名のないビルドなど）は、アプリの保存領域に置く。
/// どちらでも落ちないようにしてある。
enum LocalStore {
    struct State: Codable {
        var settings: AppSettings
        var records: RecordBook
        var pairCode: String?
        /// 同期の置き場所（0 = コードを作った端末、1 = あとから入れた端末）。
        var pairSlot: Int
        var deviceID: String
        var lastSyncedAt: Date?

        init(
            settings: AppSettings = AppSettings(),
            records: RecordBook = RecordBook(),
            pairCode: String? = nil,
            pairSlot: Int = 0,
            deviceID: String = UUID().uuidString,
            lastSyncedAt: Date? = nil
        ) {
            self.settings = settings
            self.records = records
            self.pairCode = pairCode
            self.pairSlot = pairSlot
            self.deviceID = deviceID
            self.lastSyncedAt = lastSyncedAt
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            settings = try container.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
            records = try container.decodeIfPresent(RecordBook.self, forKey: .records) ?? RecordBook()
            pairCode = try container.decodeIfPresent(String.self, forKey: .pairCode)
            pairSlot = try container.decodeIfPresent(Int.self, forKey: .pairSlot) ?? 0
            deviceID = try container.decodeIfPresent(String.self, forKey: .deviceID) ?? UUID().uuidString
            lastSyncedAt = try container.decodeIfPresent(Date.self, forKey: .lastSyncedAt)
        }

        private enum CodingKeys: String, CodingKey {
            case settings
            case records
            case pairCode
            case pairSlot
            case deviceID
            case lastSyncedAt
        }
    }

    static var directory: URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: SharedStorage.appGroupIdentifier
        ) {
            return group
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("YoruBaton", isDirectory: true)
    }

    static var fileURL: URL {
        directory.appendingPathComponent("state.json")
    }

    static func load() -> State {
        guard let data = try? Data(contentsOf: fileURL) else {
            return State()
        }
        if let state = try? YoruBatonJSON.decoder().decode(State.self, from: data) {
            return state
        }
        return State()
    }

    static func save(_ state: State) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try YoruBatonJSON.encoder().encode(state)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // 書けなくても操作は続けられるようにする。
        }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
