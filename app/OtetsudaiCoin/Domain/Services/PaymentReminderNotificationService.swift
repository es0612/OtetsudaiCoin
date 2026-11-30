import Combine
import Foundation
import UserNotifications

// MARK: - PaymentReminderNotificationServiceProtocol

protocol PaymentReminderNotificationServiceProtocol: AnyObject {
    var isEnabled: Bool { get set }
    var reminderHour: Int { get set }
    var reminderMinute: Int { get set }

    func requestAuthorization() async -> Bool
    func reschedule() async throws
    func cancelAll()
}

// MARK: - PaymentReminderNotificationService

class PaymentReminderNotificationService: PaymentReminderNotificationServiceProtocol {

    private enum UserDefaultsKey {
        static let enabled = "paymentReminderNotificationEnabled"
        static let hour = "paymentReminderNotificationHour"
        static let minute = "paymentReminderNotificationMinute"
    }

    static let notificationIdentifier = "payment-reminder"
    private static let defaultHour = 9
    private static let defaultMinute = 0

    private let notificationCenter: NotificationCenterProtocol
    private let userDefaults: UserDefaults
    private let unpaidDetector: UnpaidAllowanceDetectorService
    private let childRepository: ChildRepository
    private let helpRecordRepository: HelpRecordRepository
    private let allowancePaymentRepository: AllowancePaymentRepository
    private let helpTaskRepository: HelpTaskRepository
    private let now: () -> Date
    private var dataChangeObservers: Set<AnyCancellable> = []
    /// 変更の通知で起こした最後の予約し直し。テストはこれを待つ
    private(set) var pendingReschedule: Task<Void, Never>?

    // 設定は UserDefaults を毎回読み書きする。起動時 (ContentView) と設定画面 (SettingsView) で
    // インスタンスが 2 つあり、値を持つと設定画面で変えた値が起動時のインスタンスに届かない (#332)
    var isEnabled: Bool {
        get { userDefaults.bool(forKey: UserDefaultsKey.enabled) }
        set { userDefaults.set(newValue, forKey: UserDefaultsKey.enabled) }
    }

    var reminderHour: Int {
        get { storedInt(forKey: UserDefaultsKey.hour) ?? Self.defaultHour }
        set { userDefaults.set(newValue, forKey: UserDefaultsKey.hour) }
    }

    var reminderMinute: Int {
        get { storedInt(forKey: UserDefaultsKey.minute) ?? Self.defaultMinute }
        set { userDefaults.set(newValue, forKey: UserDefaultsKey.minute) }
    }

    private func storedInt(forKey key: String) -> Int? {
        userDefaults.object(forKey: key) == nil ? nil : userDefaults.integer(forKey: key)
    }

    init(
        notificationCenter: NotificationCenterProtocol,
        userDefaults: UserDefaults,
        unpaidDetector: UnpaidAllowanceDetectorService,
        childRepository: ChildRepository,
        helpRecordRepository: HelpRecordRepository,
        allowancePaymentRepository: AllowancePaymentRepository,
        helpTaskRepository: HelpTaskRepository,
        now: @escaping () -> Date = { Date() }
    ) {
        self.notificationCenter = notificationCenter
        self.userDefaults = userDefaults
        self.unpaidDetector = unpaidDetector
        self.childRepository = childRepository
        self.helpRecordRepository = helpRecordRepository
        self.allowancePaymentRepository = allowancePaymentRepository
        self.helpTaskRepository = helpTaskRepository
        self.now = now
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func reschedule() async throws {
        guard !Task.isCancelled else { return }
        guard isEnabled else {
            cancelAll()
            return
        }
        guard await notificationCenter.currentAuthorizationStatus() == .authorized else {
            cancelAll()
            return
        }

        // 通知を出す日を基準に、その時点で過去になる月 (今の月を含む) を数える (#332)
        let current = now()
        let fireDate = nextReminderDate(after: current)
        // 計算できてから今の予約を消す。記録・支払いの変更のたびに走るので、
        // 取得が 1 回失敗しただけで予約が消えたままにならないようにする (#332)
        let unpaidPeriods = try await collectUnpaidPeriods(referenceDate: fireDate)
        guard !Task.isCancelled else { return }
        cancelAll()
        guard !unpaidPeriods.isEmpty else { return }

        let body = buildBody(for: unpaidPeriods, now: current)
        let triggerComponents = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)

        let content = UNMutableNotificationContent()
        content.title = String(localized: "お小遣いの未払いがあります 💰")
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: Self.notificationIdentifier,
            content: content,
            trigger: trigger
        )
        guard !Task.isCancelled else { return }
        try await notificationCenter.addNotificationRequest(request)
    }

    /// 予約した時点でまだ続いている月 (`now` と同じ年月) は、記録が増えうるので額を出さない (#332)
    private func buildBody(for unpaid: [(child: Child, period: UnpaidPeriod)], now: Date) -> String {
        let nowComponents = Calendar.current.dateComponents([.year, .month], from: now)
        func isOngoing(_ period: UnpaidPeriod) -> Bool {
            period.year == nowComponents.year && period.month == nowComponents.month
        }

        if unpaid.count == 1 {
            let item = unpaid[0]
            if isOngoing(item.period) {
                return String(
                    format: String(localized: "%1$@の%2$lld月分の支払いがまだです"),
                    item.child.name,
                    item.period.month
                )
            }
            return String(
                format: String(localized: "%1$@の%2$lld月分 ¥%3$lld が未払いです"),
                item.child.name,
                item.period.month,
                item.period.expectedAmount
            )
        }

        let parts = unpaid.map { item -> String in
            if isOngoing(item.period) {
                return String(
                    format: String(localized: "%1$@%2$lld月分"),
                    item.child.name,
                    item.period.month
                )
            }
            return String(
                format: String(localized: "%1$@%2$lld月分(¥%3$lld)"),
                item.child.name,
                item.period.month,
                item.period.expectedAmount
            )
        }
        let joined = parts.joined(separator: String(localized: "、"))
        if unpaid.contains(where: { isOngoing($0.period) }) {
            // 続いている月の額は合計に足さないので、合計そのものを出さない
            return String(format: String(localized: "%1$@ の支払いがまだです"), joined)
        }
        let total = unpaid.reduce(0) { $0 + $1.period.expectedAmount }
        return String(
            format: String(localized: "%1$@ が未払いです（合計 ¥%2$lld）"),
            joined,
            total
        )
    }

    /// `now` より後で最初に来る「1 日 reminderHour:reminderMinute」。
    /// 1 日の通知時刻より前なら今日、それ以降なら来月 1 日 (#332)
    func nextReminderDate(after now: Date) -> Date {
        let cal = Calendar.current
        let thisMonthFirst = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        let thisMonthReminder = cal.date(
            bySettingHour: reminderHour, minute: reminderMinute, second: 0, of: thisMonthFirst
        )!
        if thisMonthReminder > now {
            return thisMonthReminder
        }
        return cal.date(byAdding: .month, value: 1, to: thisMonthReminder)!
    }

    private func collectUnpaidPeriods(referenceDate: Date) async throws -> [(child: Child, period: UnpaidPeriod)] {
        let children = try await childRepository.findAll()
        let allTasks = try await helpTaskRepository.findAll()
        let allPayments = try await allowancePaymentRepository.findAll()

        var result: [(Child, UnpaidPeriod)] = []
        for child in children {
            let records = try await helpRecordRepository.findByChildId(child.id)
            let periods = unpaidDetector.detectUnpaidPeriods(
                childId: child.id,
                helpRecords: records,
                payments: allPayments,
                tasks: allTasks,
                referenceDate: referenceDate
            )
            result.append(contentsOf: periods.map { (child, $0) })
        }
        return result
    }

    /// 支払い・記録・子どもの変更で予約し直す (#332)
    /// ContentView の onAppear から何度呼ばれても、購読は 1 つだけにする
    func startObservingDataChanges(center: NotificationCenter = .default) {
        guard dataChangeObservers.isEmpty else { return }
        let names: [Notification.Name] = [.allowancePaymentUpdated, .helpRecordUpdated, .childrenUpdated]
        for name in names {
            center.publisher(for: name)
                .sink { [weak self] _ in self?.scheduleRescheduleAfterDataChange() }
                .store(in: &dataChangeObservers)
        }
    }

    /// 続けて変更が来たら前の予約し直しを捨て、終わるのを待ってから次を走らせる。
    /// 古い計算の add が新しい予約を上書きしないようにするため
    private func scheduleRescheduleAfterDataChange() {
        let previous = pendingReschedule
        previous?.cancel()
        pendingReschedule = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled else { return }
            do {
                try await self?.reschedule()
            } catch {
                DebugLogger.error("支払いリマインド reschedule エラー: \(error)")
            }
        }
    }

    func cancelAll() {
        notificationCenter.removePendingNotificationRequests(
            withIdentifiers: [Self.notificationIdentifier]
        )
    }
}
