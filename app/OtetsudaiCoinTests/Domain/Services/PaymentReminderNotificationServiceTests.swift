import XCTest
import UserNotifications
@testable import OtetsudaiCoin

final class PaymentReminderNotificationServiceTests: XCTestCase {

    private var service: PaymentReminderNotificationService!
    private var mockNotificationCenter: MockNotificationCenter!
    private var userDefaults: UserDefaults!
    private var mockChildRepository: MockChildRepository!
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockAllowancePaymentRepository: MockAllowancePaymentRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var unpaidDetector: UnpaidAllowanceDetectorService!

    override func setUp() {
        super.setUp()
        userDefaults = UserDefaults(suiteName: "PaymentReminderNotificationServiceTests")!
        userDefaults.removePersistentDomain(forName: "PaymentReminderNotificationServiceTests")
        mockNotificationCenter = MockNotificationCenter()
        mockChildRepository = MockChildRepository()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockAllowancePaymentRepository = MockAllowancePaymentRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        unpaidDetector = UnpaidAllowanceDetectorService()
        service = PaymentReminderNotificationService(
            notificationCenter: mockNotificationCenter,
            userDefaults: userDefaults,
            unpaidDetector: unpaidDetector,
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            helpTaskRepository: mockHelpTaskRepository
        )
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: "PaymentReminderNotificationServiceTests")
        service = nil
        mockNotificationCenter = nil
        userDefaults = nil
        mockChildRepository = nil
        mockHelpRecordRepository = nil
        mockAllowancePaymentRepository = nil
        mockHelpTaskRepository = nil
        unpaidDetector = nil
        super.tearDown()
    }

    // MARK: - デフォルト値

    func testDefaultValues() {
        XCTAssertFalse(service.isEnabled)
        XCTAssertEqual(service.reminderHour, 9)
        XCTAssertEqual(service.reminderMinute, 0)
    }

    // MARK: - UserDefaults 永続化

    func testIsEnabledPersistsToUserDefaults() {
        service.isEnabled = true
        XCTAssertTrue(userDefaults.bool(forKey: "paymentReminderNotificationEnabled"))
    }

    func testReminderHourPersistsToUserDefaults() {
        service.reminderHour = 10
        XCTAssertEqual(userDefaults.integer(forKey: "paymentReminderNotificationHour"), 10)
    }

    func testReminderMinutePersistsToUserDefaults() {
        service.reminderMinute = 30
        XCTAssertEqual(userDefaults.integer(forKey: "paymentReminderNotificationMinute"), 30)
    }

    // MARK: - 権限リクエスト

    func testRequestAuthorizationGranted() async {
        mockNotificationCenter.grantResult = true
        let result = await service.requestAuthorization()
        XCTAssertTrue(result)
        XCTAssertEqual(mockNotificationCenter.requestAuthorizationCallCount, 1)
    }

    func testRequestAuthorizationDenied() async {
        mockNotificationCenter.grantResult = false
        let result = await service.requestAuthorization()
        XCTAssertFalse(result)
    }

    // MARK: - キャンセル

    func testCancelAllRemovesPendingPaymentReminderOnly() {
        service.cancelAll()
        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1)
        XCTAssertEqual(mockNotificationCenter.removedIdentifiers, ["payment-reminder"])
    }

    // MARK: - reschedule: 無効時

    func testRescheduleDoesNothingWhenDisabled() async throws {
        service.isEnabled = false
        try await service.reschedule()
        XCTAssertEqual(mockNotificationCenter.addCallCount, 0)
    }

    // MARK: - reschedule: 未払いなし

    func testRescheduleSkipsAddWhenNoUnpaid() async throws {
        service.isEnabled = true
        mockNotificationCenter.mockAuthorizationStatus = .authorized

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1)
        XCTAssertEqual(mockNotificationCenter.addCallCount, 0)
    }

    // MARK: - reschedule: 単一未払い

    func testRescheduleAddsNotificationForSingleUnpaidPeriod() async throws {
        let child = Child(id: UUID(), name: "さくら", themeColor: "#FF0000")
        mockChildRepository.children = [child]

        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [task]

        // 実行日に依存しないよう、今を月の半ばに固定する (#332: 1 日の通知時刻より前は当日に予約するため)
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: fixedDate(2026, 10, 15, 12))
        ]
        mockAllowancePaymentRepository.payments = []

        let service = makeService(now: fixedDate(2026, 11, 15, 12))
        service.isEnabled = true
        service.reminderHour = 10
        service.reminderMinute = 30
        mockNotificationCenter.mockAuthorizationStatus = .authorized

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1)
        let request = mockNotificationCenter.addedRequests.first
        XCTAssertEqual(request?.identifier, "payment-reminder")
        XCTAssertEqual(request?.content.title, "お小遣いの未払いがあります 💰")
        XCTAssertTrue(request?.content.body.contains("さくら") ?? false)
        XCTAssertTrue(request?.content.body.contains("¥100") ?? false)

        let trigger = request?.trigger as? UNCalendarNotificationTrigger
        XCTAssertEqual(trigger?.dateComponents.year, 2026)
        XCTAssertEqual(trigger?.dateComponents.month, 12)
        XCTAssertEqual(trigger?.dateComponents.day, 1)
        XCTAssertEqual(trigger?.dateComponents.hour, 10)
        XCTAssertEqual(trigger?.dateComponents.minute, 30)
        XCTAssertEqual(trigger?.repeats, false)
    }

    // MARK: - reschedule: 複数集約

    func testRescheduleAggregatesMultipleChildrenAndMonths() async throws {
        let cal = Calendar.current
        let lastMonth = cal.date(byAdding: .month, value: -1, to: Date())!
        let twoMonthsAgo = cal.date(byAdding: .month, value: -2, to: Date())!

        let child1 = Child(id: UUID(), name: "さくら", themeColor: "#FF0000")
        let child2 = Child(id: UUID(), name: "たろう", themeColor: "#00FF00")
        mockChildRepository.children = [child1, child2]

        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 500)
        mockHelpTaskRepository.tasks = [task]

        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child1.id, helpTaskId: task.id, recordedAt: lastMonth),
            HelpRecord(id: UUID(), childId: child1.id, helpTaskId: task.id, recordedAt: twoMonthsAgo),
            HelpRecord(id: UUID(), childId: child2.id, helpTaskId: task.id, recordedAt: lastMonth)
        ]
        mockAllowancePaymentRepository.payments = []

        service.isEnabled = true
        mockNotificationCenter.mockAuthorizationStatus = .authorized

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1)
        let body = mockNotificationCenter.addedRequests.first?.content.body ?? ""
        XCTAssertTrue(body.contains("さくら"), "さくらの未払いが含まれるべき: \(body)")
        XCTAssertTrue(body.contains("たろう"), "たろうの未払いが含まれるべき: \(body)")
        XCTAssertTrue(body.contains("合計"), "合計表示があるべき: \(body)")
        XCTAssertTrue(body.contains("¥1500"), "合計金額が表示されるべき: \(body)")
    }

    // MARK: - reschedule: 年またぎ

    func testRescheduleHandlesYearRolloverDecemberToJanuary() async throws {
        let child = Child(id: UUID(), name: "さくら", themeColor: "#FF0000")
        mockChildRepository.children = [child]
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [task]
        // 12 月の半ばに固定し、予約が翌年 1 月になることを確かめる (実行日に依存しない)
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: fixedDate(2026, 11, 15, 12))
        ]
        let service = makeService(now: fixedDate(2026, 12, 15, 12))
        service.isEnabled = true
        mockNotificationCenter.mockAuthorizationStatus = .authorized

        try await service.reschedule()

        let trigger = mockNotificationCenter.addedRequests.first?.trigger as? UNCalendarNotificationTrigger
        XCTAssertEqual(trigger?.dateComponents.year, 2027, "翌月の年が一致")
        XCTAssertEqual(trigger?.dateComponents.month, 1, "翌月の月が一致")
    }

    // MARK: - reschedule: 認可なし

    func testRescheduleSkipsWhenAuthorizationDenied() async throws {
        let child = Child(id: UUID(), name: "さくら", themeColor: "#FF0000")
        mockChildRepository.children = [child]
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id,
                       recordedAt: Calendar.current.date(byAdding: .month, value: -1, to: Date())!)
        ]
        service.isEnabled = true
        mockNotificationCenter.mockAuthorizationStatus = .denied

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1, "cancelAll は呼ばれる")
        XCTAssertEqual(mockNotificationCenter.addCallCount, 0, "認可なしなら add されない")
    }

    func testLoadsPersistedValuesOnInit() {
        userDefaults.set(true, forKey: "paymentReminderNotificationEnabled")
        userDefaults.set(8, forKey: "paymentReminderNotificationHour")
        userDefaults.set(15, forKey: "paymentReminderNotificationMinute")

        let newService = PaymentReminderNotificationService(
            notificationCenter: mockNotificationCenter,
            userDefaults: userDefaults,
            unpaidDetector: unpaidDetector,
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            helpTaskRepository: mockHelpTaskRepository
        )

        XCTAssertTrue(newService.isEnabled)
        XCTAssertEqual(newService.reminderHour, 8)
        XCTAssertEqual(newService.reminderMinute, 15)
    }

    // MARK: - #332: 予約日は「次に来る 1 日」、締まっていない月は額を出さない

    private func fixedDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func makeService(now: Date) -> PaymentReminderNotificationService {
        PaymentReminderNotificationService(
            notificationCenter: mockNotificationCenter,
            userDefaults: userDefaults,
            unpaidDetector: unpaidDetector,
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            helpTaskRepository: mockHelpTaskRepository,
            now: { now }
        )
    }

    /// さくら・coinRate 100 で、渡した日時ごとに記録を 1 件作る
    @discardableResult
    private func seedSakura(recordsAt dates: [Date]) -> Child {
        let child = Child(id: UUID(), name: "さくら", themeColor: "#FF0000")
        mockChildRepository.children = [child]
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = dates.map {
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: $0)
        }
        mockAllowancePaymentRepository.payments = []
        return child
    }

    private var addedTrigger: DateComponents? {
        (mockNotificationCenter.addedRequests.first?.trigger as? UNCalendarNotificationTrigger)?.dateComponents
    }

    private var addedBody: String {
        mockNotificationCenter.addedRequests.first?.content.body ?? ""
    }

    func testOngoingMonthIsListedWithoutAmount() async throws {
        seedSakura(recordsAt: [
            fixedDate(2026, 10, 15, 12),
            fixedDate(2026, 11, 3, 12), fixedDate(2026, 11, 10, 12), fixedDate(2026, 11, 20, 12)
        ])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1)
        XCTAssertEqual(addedTrigger?.year, 2026)
        XCTAssertEqual(addedTrigger?.month, 12)
        XCTAssertEqual(addedTrigger?.day, 1)
        XCTAssertEqual(addedTrigger?.hour, 9)
        XCTAssertTrue(addedBody.contains("10月"), addedBody)
        XCTAssertTrue(addedBody.contains("¥100"), addedBody)
        XCTAssertTrue(addedBody.contains("11月"), addedBody)
        XCTAssertFalse(addedBody.contains("¥300"), "続いている月の額は出さない: \(addedBody)")
        XCTAssertFalse(addedBody.contains("¥400"), "続いている月を合計に足さない: \(addedBody)")
        XCTAssertFalse(addedBody.contains("合計"), addedBody)
    }

    func testSingleOngoingMonthUsesNoAmountText() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 11, 3, 12), fixedDate(2026, 11, 10, 12), fixedDate(2026, 11, 20, 12)])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true

        try await service.reschedule()

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1)
        XCTAssertEqual(addedBody, "さくらの11月分の支払いがまだです")
    }

    func testOnFirstDayBeforeReminderTimeSchedulesToday() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 11, 3, 12), fixedDate(2026, 11, 10, 12), fixedDate(2026, 11, 20, 12)])
        let service = makeService(now: fixedDate(2026, 12, 1, 8))
        service.isEnabled = true

        try await service.reschedule()

        XCTAssertEqual(addedTrigger?.year, 2026)
        XCTAssertEqual(addedTrigger?.month, 12)
        XCTAssertEqual(addedTrigger?.day, 1)
        XCTAssertEqual(addedTrigger?.hour, 9)
        XCTAssertTrue(addedBody.contains("¥300"), "11 月は締まっているので額を出す: \(addedBody)")
    }

    func testOnFirstDayAfterReminderTimeSchedulesNextMonth() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 11, 3, 12), fixedDate(2026, 11, 10, 12), fixedDate(2026, 11, 20, 12)])
        let service = makeService(now: fixedDate(2026, 12, 1, 10))
        service.isEnabled = true

        try await service.reschedule()

        XCTAssertEqual(addedTrigger?.year, 2027)
        XCTAssertEqual(addedTrigger?.month, 1)
        XCTAssertEqual(addedTrigger?.day, 1)
        XCTAssertTrue(addedBody.contains("11月"), addedBody)
        XCTAssertTrue(addedBody.contains("¥300"), addedBody)
    }

    func testOngoingDecemberSchedulesJanuaryNextYear() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 12, 3, 12), fixedDate(2026, 12, 10, 12), fixedDate(2026, 12, 20, 12)])
        let service = makeService(now: fixedDate(2026, 12, 28, 10))
        service.isEnabled = true

        try await service.reschedule()

        XCTAssertEqual(addedTrigger?.year, 2027)
        XCTAssertEqual(addedTrigger?.month, 1)
        XCTAssertEqual(addedTrigger?.day, 1)
        XCTAssertEqual(addedBody, "さくらの12月分の支払いがまだです")
    }

    func testRescheduleUsesSettingsChangedByAnotherInstance() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let launchInstance = makeService(now: fixedDate(2026, 11, 28, 10))
        let settingsInstance = makeService(now: fixedDate(2026, 11, 28, 10))
        settingsInstance.isEnabled = true
        settingsInstance.reminderHour = 7

        try await launchInstance.reschedule()

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1, "設定画面でオンにした値を、起動時のインスタンスも使う")
        XCTAssertEqual(addedTrigger?.hour, 7)
    }

    // MARK: - #332: 支払い・記録・子どもの変更で予約し直す

    func testPaymentNotificationReschedulesAndDropsPaidMonth() async throws {
        let child = seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true
        let center = NotificationCenter()
        service.startObservingDataChanges(center: center)
        try await service.reschedule()
        XCTAssertEqual(mockNotificationCenter.addCallCount, 1, "前提: 10 月分の通知が予約されている")

        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: 10, year: 2026,
                             paidAt: fixedDate(2026, 11, 28, 10))
        ]
        center.post(name: .allowancePaymentUpdated, object: nil)
        await service.pendingReschedule?.value

        XCTAssertEqual(mockNotificationCenter.removeCallCount, 2, "支払いの後に予約を消し直す")
        XCTAssertEqual(mockNotificationCenter.addCallCount, 1, "払い済みの月の通知は作り直さない")
    }

    func testHelpRecordNotificationReschedules() async throws {
        let child = seedSakura(recordsAt: [])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true
        let center = NotificationCenter()
        service.startObservingDataChanges(center: center)

        let taskId = try XCTUnwrap(mockHelpTaskRepository.tasks.first?.id)
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: taskId, recordedAt: fixedDate(2026, 10, 15, 12))
        ]
        center.post(name: .helpRecordUpdated, object: nil)
        await service.pendingReschedule?.value

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1)
        XCTAssertTrue(addedBody.contains("¥100"), addedBody)
    }

    func testSecondChangeCancelsFirstReschedule() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true
        let center = NotificationCenter()
        service.startObservingDataChanges(center: center)

        center.post(name: .helpRecordUpdated, object: nil)
        center.post(name: .childrenUpdated, object: nil)
        await service.pendingReschedule?.value

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1, "古い計算の予約を重ねて足さない")
    }

    func testStartObservingTwiceDoesNotDoubleReschedule() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true
        let center = NotificationCenter()
        service.startObservingDataChanges(center: center)
        service.startObservingDataChanges(center: center)

        center.post(name: .helpRecordUpdated, object: nil)
        await service.pendingReschedule?.value

        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1, "onAppear で 2 回呼ばれても購読は 1 つ")
    }

    // MARK: - #332 最終レビュー: 計算の途中の変更・取得の失敗

    func testFetchFailureKeepsExistingSchedule() async throws {
        seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let service = makeService(now: fixedDate(2026, 11, 28, 10))
        service.isEnabled = true
        try await service.reschedule()
        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1, "前提: 1 回目の予約で消してから足した")

        mockHelpRecordRepository.shouldThrowError = true
        do {
            try await service.reschedule()
            XCTFail("記録の取得の失敗は呼び出し元に伝わる")
        } catch {}

        XCTAssertEqual(mockNotificationCenter.removeCallCount, 1, "計算できなかったときは今の予約を消さない")
    }

    func testChangeDuringComputationDropsTheOlderResult() async throws {
        let child = seedSakura(recordsAt: [fixedDate(2026, 10, 15, 12)])
        let gated = GatedChildRepository(children: [child])
        let service = PaymentReminderNotificationService(
            notificationCenter: mockNotificationCenter,
            userDefaults: userDefaults,
            unpaidDetector: unpaidDetector,
            childRepository: gated,
            helpRecordRepository: mockHelpRecordRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            helpTaskRepository: mockHelpTaskRepository,
            now: { [unowned self] in self.fixedDate(2026, 11, 28, 10) }
        )
        service.isEnabled = true
        let center = NotificationCenter()
        service.startObservingDataChanges(center: center)

        // 1 回目は子どもの取得で止まり、計算の途中にいる
        center.post(name: .helpRecordUpdated, object: nil)
        await waitUntil { gated.isWaiting }

        // 計算の途中で記録が増え、2 回目の変更が来る
        let taskId = try XCTUnwrap(mockHelpTaskRepository.tasks.first?.id)
        mockHelpRecordRepository.records.append(
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: taskId, recordedAt: fixedDate(2026, 10, 20, 12))
        )
        center.post(name: .helpRecordUpdated, object: nil)
        gated.open()
        await service.pendingReschedule?.value

        XCTAssertEqual(mockNotificationCenter.addCallCount, 1, "古い計算の結果は足さない")
        XCTAssertTrue(addedBody.contains("¥200"), "新しい記録で計算した本文: \(addedBody)")
    }
}

/// 最初の findAll を open() まで止める ChildRepository (#332)。計算の途中で次の変更が来る場面を作る
private final class GatedChildRepository: ChildRepository {
    private let children: [Child]
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    init(children: [Child]) {
        self.children = children
    }

    var isWaiting: Bool {
        lock.lock(); defer { lock.unlock() }
        return continuation != nil
    }

    func open() {
        lock.lock()
        isOpen = true
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume()
    }

    func findAll() async throws -> [Child] {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            lock.lock()
            if isOpen {
                lock.unlock()
                cont.resume()
            } else {
                continuation = cont
                lock.unlock()
            }
        }
        return children
    }

    func save(_ child: Child) async throws {}
    func findById(_ id: UUID) async throws -> Child? { children.first { $0.id == id } }
    func delete(_ id: UUID) async throws {}
    func update(_ child: Child) async throws {}
}
