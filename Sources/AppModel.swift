import Foundation
import SwiftUI
import UIKit
import WidgetKit
import YoruBatonCore

/// 画面の状態をひとつにまとめる。設定・記録・同期・課金の入口。
@MainActor
final class AppModel: ObservableObject {
    enum SyncStatus: Equatable {
        case localOnly
        case idle
        case syncing
        case synced(Date)
        case waiting
    }

    @Published private(set) var settings: AppSettings
    @Published private(set) var records: RecordBook
    @Published private(set) var pairCode: String?
    /// 同期の置き場所（0 = コードを作った端末、1 = あとから入れた端末）。
    @Published private(set) var pairSlot: Int
    @Published private(set) var syncStatus: SyncStatus
    @Published private(set) var lastSyncedAt: Date?
    @Published var notice: String?

    let proStore = ProStore()
    /// 外部の育児記録データフィード（ぴよログ形式）。
    let piyoLog = PiyoLogService()

    private let syncService = SyncService()
    private var deviceID: String
    private var isDirty = false
    private var syncTask: Task<Void, Never>?

    init() {
        let state = LocalStore.load()
        self.settings = state.settings
        self.records = state.records.pruningOverrides(before: Date())
        self.pairCode = state.pairCode
        self.pairSlot = state.pairSlot
        self.deviceID = state.deviceID
        self.lastSyncedAt = state.lastSyncedAt
        self.syncStatus = state.pairCode == nil ? .localOnly : .idle

        proStore.onEntitlementChange = { [weak self] in
            Task { @MainActor in
                self?.writeSnapshot()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    // MARK: - 見せる値

    var proUnlocked: Bool {
        proStore.isPurchased || settings.proPreview
    }

    var isPaired: Bool {
        pairCode != nil
    }

    var canShowProPreview: Bool {
        BuildChannel.allowsProPreview
    }

    /// 最初の設定（シフトの設定）がまだか。
    var needsOnboarding: Bool {
        !settings.onboardingCompleted
    }

    var mySide: ShiftOwner { settings.mySide }
    var partnerSide: ShiftOwner { settings.mySide.other }

    func snapshot(at date: Date) -> DutySnapshot {
        ShiftPlanner(schedule: settings.schedule).snapshot(at: date, overrides: records.overrides)
    }

    func summary(days: Int) -> BalanceSummary {
        let now = Date()
        let window = BalanceCalculator.window(days: days, endingAt: now)
        return BalanceCalculator.summarize(
            planner: ShiftPlanner(schedule: settings.schedule),
            records: records,
            window: window,
            now: now
        )
    }

    var syncLabel: String {
        switch syncStatus {
        case .localOnly: return "この端末だけ"
        case .idle: return "つながっています"
        case .syncing: return "同期しています"
        case .synced(let date): return "同期 \(TimeText.clock(date))"
        case .waiting: return "つながりません"
        }
    }

    // MARK: - 起動

    func start() {
        Task { await proStore.load() }
        Task { await piyoLog.refreshIfNeeded() }
        writeSnapshot()
        if settings.notificationsEnabled {
            NotificationScheduler.reschedule(settings: settings)
        }
        startSyncLoop()
    }

    func handleSceneActive() {
        if pairCode != nil {
            Task { await syncOnce() }
        }
    }

    // MARK: - 設定

    func setMySide(_ side: ShiftOwner) {
        settings.mySide = side == .second ? .second : .first
        commit()
    }

    func setNames(first: String, second: String) {
        let names = ParentNames(first: first, second: second)
        guard names != settings.names else { return }
        settings.names = names
        commit(namesChanged: true, rescheduleNotifications: true)
    }

    func applyPreset(_ preset: ShiftPreset) {
        applyShift(
            startMinute: preset.startMinute,
            handoffMinute: preset.handoffMinute,
            endMinute: preset.endMinute
        )
    }

    func applyShift(startMinute: Int, handoffMinute: Int, endMinute: Int) {
        let schedule = ShiftSchedule.twoShift(
            startMinute: startMinute,
            handoffMinute: handoffMinute,
            endMinute: endMinute
        )
        guard schedule.segments != settings.schedule.segments else { return }
        settings.schedule = schedule
        records.overrides.removeAll()
        commit(scheduleChanged: true, rescheduleNotifications: true)
    }

    func setNotifications(enabled: Bool) {
        if enabled {
            Task {
                let granted = await NotificationScheduler.requestAuthorization()
                guard granted else {
                    show("通知が許可されていません。端末の設定から許可してください。")
                    return
                }
                settings.notificationsEnabled = true
                NotificationScheduler.reschedule(settings: settings)
                commit()
            }
        } else {
            settings.notificationsEnabled = false
            NotificationScheduler.cancelAll()
            commit()
        }
    }

    func setPreNotice(_ minutes: Int?) {
        settings.preNoticeMinutes = minutes
        commit(rescheduleNotifications: settings.notificationsEnabled)
    }

    func setProPreview(_ enabled: Bool) {
        settings.proPreview = enabled
        commit()
    }

    // MARK: - 初回の設定

    /// 最初の画面で決めた呼び名・この端末の側・シフトをまとめて入れる。
    func finishOnboarding(names first: String, second: String, mySide: ShiftOwner, preset: ShiftPreset?) {
        let now = Date()
        settings.names = ParentNames(first: first, second: second)
        settings.namesUpdatedAt = now
        settings.mySide = mySide == .second ? .second : .first
        if let preset {
            settings.schedule = preset.schedule
            settings.scheduleUpdatedAt = now
            records.overrides.removeAll()
        }
        settings.onboardingCompleted = true
        commit(rescheduleNotifications: settings.notificationsEnabled)
    }

    /// 今は決めずに、標準のシフトで始める。
    func skipOnboarding() {
        settings.onboardingCompleted = true
        commit()
    }

    // MARK: - 当番

    /// いま交代する。この時間帯の残りだけを相手に渡す。
    func swapDutyNow() {
        let now = Date()
        let current = snapshot(at: now)
        guard current.owner.isSingle else { return }
        let override = DutyOverride(from: now, to: current.currentEnd, owner: current.owner.other)
        records.overrides.append(override)
        commit()
        show("\(settings.names.name(current.owner.other))に渡しました")
        Task { await syncOnce() }
    }

    func clearTodayOverrides() {
        let now = Date()
        records.overrides.removeAll { $0.to > now }
        commit()
    }

    // MARK: - 睡眠

    func activeSleep(for owner: ShiftOwner) -> SleepRecord? {
        records.activeSleep(for: owner, now: Date())
    }

    func toggleSleep(for owner: ShiftOwner) {
        let now = Date()
        if let active = records.activeSleep(for: owner, now: now),
           let index = records.sleeps.firstIndex(where: { $0.id == active.id }) {
            records.sleeps[index].end = now
            records.sleeps[index].updatedAt = now
        } else {
            records.sleeps.append(SleepRecord(owner: owner, start: now))
        }
        commit()
    }

    func deleteSleep(id: UUID) {
        guard let index = records.sleeps.firstIndex(where: { $0.id == id }) else { return }
        records.sleeps[index].isDeleted = true
        records.sleeps[index].updatedAt = Date()
        commit()
    }

    // MARK: - フリーDAY

    func hasFreeDayToday(for owner: ShiftOwner) -> Bool {
        let calendar = Calendar.current
        return records.freeDays.contains {
            !$0.isDeleted && $0.owner == owner && calendar.isDateInToday($0.day)
        }
    }

    func toggleFreeDay(for owner: ShiftOwner) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        if let index = records.freeDays.firstIndex(where: {
            !$0.isDeleted && $0.owner == owner && calendar.isDate($0.day, inSameDayAs: today)
        }) {
            records.freeDays[index].isDeleted = true
            records.freeDays[index].updatedAt = Date()
        } else {
            records.freeDays.append(FreeDayRecord(owner: owner, day: today))
        }
        commit()
    }

    // MARK: - メモ

    func addMemo(text: String, template: MemoTemplate) {
        let cleaned = HandoffMemo.cleaned(text)
        guard !cleaned.isEmpty else { return }
        records.memos.append(HandoffMemo(author: settings.mySide, template: template, text: cleaned))
        commit()
    }

    func deleteMemo(id: UUID) {
        guard let index = records.memos.firstIndex(where: { $0.id == id }) else { return }
        records.memos[index].isDeleted = true
        records.memos[index].updatedAt = Date()
        commit()
        // 相手の端末にも「消した」を届ける。
        Task { await syncOnce() }
    }

    var recentMemos: [HandoffMemo] {
        records.memos
            .filter { !$0.isDeleted }
            .sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - 緊急の交代

    func sendSOS() {
        records.sos.append(SOSAlert(owner: settings.mySide))
        commit()
        show(isPaired ? "相手の端末に合図を送りました" : "この端末に記録しました")
        Task { await syncOnce() }
    }

    func acknowledgeSOS(id: UUID) {
        guard let index = records.sos.firstIndex(where: { $0.id == id }) else { return }
        records.sos[index].acknowledgedAt = Date()
        commit()
        Task { await syncOnce() }
    }

    var openSOSFromPartner: SOSAlert? {
        records.sos.first { $0.isOpen && $0.owner != settings.mySide }
    }

    // MARK: - ペアリング

    func createPairCode() {
        let code = PairCode.random()
        pairCode = code
        pairSlot = 0
        isDirty = true
        commit()
        startSyncLoop()
        Task { await syncOnce() }
    }

    func joinPair(code raw: String) {
        guard PairCode.isValid(raw) else {
            show("6桁の数字を入れてください")
            return
        }
        pairCode = PairCode.normalize(raw)
        pairSlot = 1
        isDirty = true
        commit()
        startSyncLoop()
        Task { await syncOnce() }
    }

    func unpair() {
        syncTask?.cancel()
        syncTask = nil
        let previous = pairCode
        pairCode = nil
        syncStatus = .localOnly
        commit()
        if let previous {
            let slot = pairSlot
            Task { await syncService.deleteSharedData(code: previous, side: slot) }
        }
    }

    func copyPairCode() {
        guard let pairCode else { return }
        UIPasteboard.general.string = PairCode.formatted(pairCode)
        show("コードを写しました")
    }

    // MARK: - 同期

    private func startSyncLoop() {
        syncTask?.cancel()
        syncTask = nil
        guard pairCode != nil else {
            syncStatus = .localOnly
            return
        }
        syncStatus = .idle
        syncTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.syncOnce()
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    func syncNow() {
        Task { await syncOnce() }
    }

    func syncOnce() async {
        guard let code = pairCode else { return }
        guard syncService.isAvailable else {
            syncStatus = .localOnly
            return
        }

        syncStatus = .syncing

        if isDirty {
            do {
                try await syncService.push(makeEnvelope().pruned(now: Date()), code: code, side: pairSlot)
                isDirty = false
            } catch {
                syncStatus = .waiting
            }
        }

        do {
            let remotes = try await syncService.pullAll(code: code)
            for remote in remotes {
                merge(remote)
            }
            lastSyncedAt = Date()
            syncStatus = .synced(lastSyncedAt ?? Date())
            LocalStore.save(makeState())
        } catch {
            syncStatus = .waiting
        }
    }

    private func merge(_ remote: SyncEnvelope) {
        let previousNames = settings.names
        let previousSchedule = settings.schedule
        let known = Set(records.sos.map(\.id))

        let merged = SyncMerger.merge(makeEnvelope(), remote)
        settings.names = merged.names
        settings.schedule = merged.schedule
        settings.namesUpdatedAt = merged.namesUpdatedAt
        settings.scheduleUpdatedAt = merged.scheduleUpdatedAt
        records = merged.records.pruningOverrides(before: Date())

        let arriving = merged.records.sos.filter {
            !known.contains($0.id) && $0.owner != settings.mySide && $0.isOpen
        }
        for alert in arriving {
            NotificationScheduler.postPartnerSOS(from: alert.owner, names: settings.names)
        }

        let settingsChanged = previousNames != settings.names || previousSchedule.segments != settings.schedule.segments
        writeSnapshot()
        if settingsChanged {
            WidgetCenter.shared.reloadAllTimelines()
            NotificationScheduler.reschedule(settings: settings)
        }
        LocalStore.save(makeState())
        objectWillChange.send()
    }

    private func makeEnvelope() -> SyncEnvelope {
        SyncEnvelope(
            deviceID: deviceID,
            updatedAt: Date(),
            namesUpdatedAt: settings.namesUpdatedAt,
            scheduleUpdatedAt: settings.scheduleUpdatedAt,
            names: settings.names,
            schedule: settings.schedule,
            records: records
        )
    }

    private func makeState() -> LocalStore.State {
        LocalStore.State(
            settings: settings,
            records: records,
            pairCode: pairCode,
            pairSlot: pairSlot,
            deviceID: deviceID,
            lastSyncedAt: lastSyncedAt
        )
    }

    // MARK: - 書き込み

    private func commit(
        namesChanged: Bool = false,
        scheduleChanged: Bool = false,
        rescheduleNotifications: Bool = false
    ) {
        let now = Date()
        if namesChanged { settings.namesUpdatedAt = now }
        if scheduleChanged { settings.scheduleUpdatedAt = now }
        isDirty = true
        LocalStore.save(makeState())
        writeSnapshot()
        WidgetCenter.shared.reloadAllTimelines()
        if rescheduleNotifications {
            NotificationScheduler.reschedule(settings: settings)
        }
        objectWillChange.send()
    }

    private func writeSnapshot() {
        let now = Date()
        let snapshot = WidgetSnapshot(
            names: settings.names,
            schedule: settings.schedule,
            overrides: records.overrides.filter { $0.to > now.addingTimeInterval(-1800) },
            proUnlocked: proUnlocked,
            paired: pairCode != nil,
            updatedAt: now
        )
        SharedStorage.write(snapshot)
    }

    func show(_ message: String) {
        notice = message
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if self?.notice == message {
                self?.notice = nil
            }
        }
    }
}
