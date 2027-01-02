import XCTest
@testable import OtetsudaiCoin

final class HomeViewModelTests: XCTestCase {
    private var viewModel: HomeViewModel!
    private var mockChildRepository: MockChildRepository!
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var mockAllowanceCalculator: MockAllowanceCalculator!
    private var mockAllowancePaymentRepository: MockAllowancePaymentRepository!
    
    @MainActor
    override func setUp() {
        super.setUp()
        mockChildRepository = MockChildRepository()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        mockAllowanceCalculator = MockAllowanceCalculator()
        mockAllowancePaymentRepository = MockAllowancePaymentRepository()
        
        viewModel = HomeViewModel(
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowanceCalculator: mockAllowanceCalculator,
            allowancePaymentRepository: mockAllowancePaymentRepository
        )
    }
    
    override func tearDown() {
        viewModel = nil
        mockAllowancePaymentRepository = nil
        mockAllowanceCalculator = nil
        mockHelpTaskRepository = nil
        mockHelpRecordRepository = nil
        mockChildRepository = nil
        super.tearDown()
    }
    
    @MainActor
    func testInitialState() {
        XCTAssertNil(viewModel.selectedChild)
        XCTAssertEqual(viewModel.monthlyAllowance, 0)
        XCTAssertEqual(viewModel.consecutiveDays, 0)
        XCTAssertEqual(viewModel.totalRecordsThisMonth, 0)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
    }

    // #44: View 側の `.task` から呼ばれる loadChildrenAsync の挙動を確認
    @MainActor
    func testLoadChildrenAsyncPopulatesChildrenAndFinishesLoading() async {
        let child1 = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let child2 = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        mockChildRepository.children = [child1, child2]

        await viewModel.loadChildrenAsync()

        XCTAssertEqual(viewModel.children.count, 2)
        XCTAssertEqual(viewModel.children.map { $0.id }, [child1.id, child2.id])
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
    }

    @MainActor
    func testLoadChildrenAsyncSurfacesErrorMessageOnFailure() async {
        mockChildRepository.shouldThrowError = true

        await viewModel.loadChildrenAsync()

        XCTAssertTrue(viewModel.children.isEmpty)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNotNil(viewModel.errorMessage)
    }

    @MainActor
    func testSelectChild() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: Date())
        ]
        
        mockHelpRecordRepository.records = records
        mockAllowanceCalculator.monthlyAllowance = 500
        mockAllowanceCalculator.consecutiveDays = 3
        
        viewModel.selectChild(child)
        
        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
        XCTAssertEqual(viewModel.selectedChild?.name, "太郎")
    }
    
    
    @MainActor
    func testSelectSameChildMultipleTimes() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: Date())
        ]
        
        mockHelpRecordRepository.records = records
        mockAllowanceCalculator.monthlyAllowance = 500
        mockAllowanceCalculator.consecutiveDays = 3
        
        // 最初の選択
        viewModel.selectChild(child)
        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
        
        // APIコール回数をリセット
        mockHelpRecordRepository.resetCallCount()
        mockHelpTaskRepository.resetCallCount()
        
        // 同じ子供を再選択
        viewModel.selectChild(child)
        
        // APIコールが実行されないことを確認
        XCTAssertEqual(mockHelpRecordRepository.findCallCount, 0)
        XCTAssertEqual(mockHelpTaskRepository.findCallCount, 0)
        
        // 選択された子供は変わらず
        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
    }
    
    @MainActor
    func testSelectDifferentChildAfterSameChild() async {
        let child1 = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let child2 = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        
        mockHelpRecordRepository.records = []
        mockAllowanceCalculator.monthlyAllowance = 300
        
        // 最初の子供を選択
        viewModel.selectChild(child1)
        XCTAssertEqual(viewModel.selectedChild?.id, child1.id)
        
        // 非同期処理完了を待つ
        await viewModel.refreshDataTask?.value

        // 同じ子供を再選択（refreshDataは呼ばれない）
        mockHelpRecordRepository.resetCallCount()
        viewModel.selectChild(child1)
        XCTAssertEqual(mockHelpRecordRepository.findCallCount, 0)

        // 異なる子供を選択（refreshDataが呼ばれる）
        viewModel.selectChild(child2)
        XCTAssertEqual(viewModel.selectedChild?.id, child2.id)

        // 非同期処理完了を待つ
        await viewModel.refreshDataTask?.value

        XCTAssertEqual(mockHelpRecordRepository.findCallCount, 1)
    }

    @MainActor
    func testCheckUnpaidAllowancesWithNoUnpaid() async {
        let mockUnpaidDetector = MockUnpaidAllowanceDetectorService()
        mockUnpaidDetector.unpaidPeriods = []

        viewModel = createViewModelWithUnpaidDetector(unpaidDetector: mockUnpaidDetector)

        await viewModel.checkUnpaidAllowances()

        XCTAssertFalse(viewModel.hasUnpaidAllowances)
        XCTAssertTrue(viewModel.unpaidPeriods.isEmpty)
        XCTAssertNil(viewModel.unpaidWarningMessage)
    }
    
    @MainActor
    func testCheckUnpaidAllowancesWithUnpaidPeriods() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let unpaidPeriod = UnpaidPeriod(
            childId: child.id,
            month: 6,
            year: 2024,
            expectedAmount: 150
        )

        let mockUnpaidDetector = MockUnpaidAllowanceDetectorService()
        mockUnpaidDetector.unpaidPeriods = [unpaidPeriod]

        viewModel = createViewModelWithUnpaidDetector(unpaidDetector: mockUnpaidDetector)
        viewModel.children = [child]

        await viewModel.checkUnpaidAllowances()

        XCTAssertTrue(viewModel.hasUnpaidAllowances)
        XCTAssertEqual(viewModel.unpaidPeriods.count, 1)
        XCTAssertEqual(viewModel.unpaidPeriods.first?.childId, child.id)
        XCTAssertNotNil(viewModel.unpaidWarningMessage)
        XCTAssertTrue(viewModel.unpaidWarningMessage!.contains("太郎"))
        XCTAssertTrue(viewModel.unpaidWarningMessage!.contains("150"))
        // #301: 文言は String Catalog 経由（en ロケールで日本語の文が出ない）
        XCTAssertEqual(
            viewModel.unpaidWarningMessage,
            String(localized: "\("太郎")の未支払いのお小遣いが\(150)コインあります。月のまとめから支払えます。")
        )
    }
    
    @MainActor
    func testCheckUnpaidAllowancesWithMultipleChildren() async {
        let child1 = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let child2 = Child(id: UUID(), name: "花子", themeColor: "#33FF57")

        let unpaidPeriods = [
            UnpaidPeriod(childId: child1.id, month: 6, year: 2024, expectedAmount: 150),
            UnpaidPeriod(childId: child2.id, month: 5, year: 2024, expectedAmount: 200)
        ]

        let mockUnpaidDetector = MockUnpaidAllowanceDetectorService()
        mockUnpaidDetector.unpaidPeriods = unpaidPeriods

        viewModel = createViewModelWithUnpaidDetector(unpaidDetector: mockUnpaidDetector)
        viewModel.children = [child1, child2]

        await viewModel.checkUnpaidAllowances()

        XCTAssertTrue(viewModel.hasUnpaidAllowances)
        XCTAssertEqual(viewModel.unpaidPeriods.count, 2)
        XCTAssertEqual(viewModel.totalUnpaidAmount, 350)
        XCTAssertNotNil(viewModel.unpaidWarningMessage)
        // #301: ロケールに依存しないように、String Catalog 経由の期待値と比べる（旧: contains("2人")）
        XCTAssertEqual(
            viewModel.unpaidWarningMessage,
            String(localized: "\(2)人の子供に未支払いのお小遣いが合計\(350)コインあります。月のまとめから支払えます。")
        )
        XCTAssertTrue(viewModel.unpaidWarningMessage!.contains("350"))
    }

    // MARK: - 未払い期間の表示 (#301)

    /// ja では従来の「2024年6月」表記のまま (非退行)。
    @MainActor
    func testUnpaidPeriodsTextJapaneseLocaleKeepsCurrentStyle() {
        let childId = UUID()
        viewModel.unpaidPeriods = [
            UnpaidPeriod(childId: childId, month: 6, year: 2024, expectedAmount: 150),
            UnpaidPeriod(childId: childId, month: 5, year: 2024, expectedAmount: 200)
        ]

        let text = viewModel.unpaidPeriodsText(locale: Locale(identifier: "ja_JP"))

        XCTAssertEqual(text, "2024年6月, 2024年5月", "rendered: \(text)")
    }

    /// en では「年」「月」の日本語固定書式ではなく、locale の月名になる。
    @MainActor
    func testUnpaidPeriodsTextEnglishLocaleUsesLocalizedMonth() {
        let childId = UUID()
        viewModel.unpaidPeriods = [
            UnpaidPeriod(childId: childId, month: 6, year: 2024, expectedAmount: 150),
            UnpaidPeriod(childId: childId, month: 5, year: 2024, expectedAmount: 200)
        ]

        let text = viewModel.unpaidPeriodsText(locale: Locale(identifier: "en_US"))

        XCTAssertEqual(text, "June 2024, May 2024", "rendered: \(text)")
        XCTAssertFalse(text.contains("年"), "en locale に日本語表記が混入: \(text)")
    }

    /// #308: 2 人が同じ月を未払いだと、期間が子どもの数だけ重複して出ていた。
    /// 表示の文字列だけ年月の重複を除いて新しい順に並べ、元の unpaidPeriods（件数・合計）は変えない。
    /// 年をまたぐ月で、並べ替えも確かめる。最初に出てくるのが古い月 (2025年12月) なので、
    /// 並べ替えを外すと「2025年12月, 2026年1月」になって落ちる (mutation で確認済み)。
    @MainActor
    func testUnpaidPeriodsTextRemovesDuplicateMonthsAcrossChildren() async {
        let child1 = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let child2 = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        let mockUnpaidDetector = MockUnpaidAllowanceDetectorService()
        mockUnpaidDetector.unpaidPeriods = [
            UnpaidPeriod(childId: child1.id, month: 12, year: 2025, expectedAmount: 100),
            UnpaidPeriod(childId: child2.id, month: 1, year: 2026, expectedAmount: 100),
            UnpaidPeriod(childId: child2.id, month: 12, year: 2025, expectedAmount: 100)
        ]
        viewModel = createViewModelWithUnpaidDetector(unpaidDetector: mockUnpaidDetector)
        viewModel.children = [child1, child2]

        await viewModel.checkUnpaidAllowances()

        XCTAssertEqual(viewModel.unpaidPeriods.count, 3, "元のデータは重複を除かない")
        XCTAssertEqual(viewModel.totalUnpaidAmount, 300)
        let ja = viewModel.unpaidPeriodsText(locale: Locale(identifier: "ja_JP"))
        XCTAssertEqual(ja, "2026年1月, 2025年12月", "rendered: \(ja)")
        let en = viewModel.unpaidPeriodsText(locale: Locale(identifier: "en_US"))
        XCTAssertEqual(en, "January 2026, December 2025", "rendered: \(en)")
    }

    /// バナーの名前は、未払いのある子だけを登録の順に 1 回ずつ。未払いの無い子（次郎）は出さない。
    @MainActor
    func testUnpaidChildNamesTextListsOnlyUnpaidChildrenInOrder() {
        let children = ["太郎", "次郎", "花子"].map { Child(id: UUID(), name: $0, themeColor: "#FF5733") }
        viewModel.children = children
        viewModel.unpaidPeriods = [
            UnpaidPeriod(childId: children[2].id, month: 12, year: 2025, expectedAmount: 100),
            UnpaidPeriod(childId: children[0].id, month: 12, year: 2025, expectedAmount: 100),
            UnpaidPeriod(childId: children[0].id, month: 11, year: 2025, expectedAmount: 100)
        ]

        XCTAssertEqual(viewModel.unpaidChildNamesText(locale: Locale(identifier: "ja_JP")), "太郎、花子")
        XCTAssertEqual(viewModel.unpaidChildNamesText(locale: Locale(identifier: "en_US")), "太郎 and 花子")
    }
    
    @MainActor
    func testDismissUnpaidWarning() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let unpaidPeriod = UnpaidPeriod(
            childId: child.id,
            month: 6,
            year: 2024,
            expectedAmount: 150
        )

        let mockUnpaidDetector = MockUnpaidAllowanceDetectorService()
        mockUnpaidDetector.unpaidPeriods = [unpaidPeriod]

        viewModel = createViewModelWithUnpaidDetector(unpaidDetector: mockUnpaidDetector)
        viewModel.children = [child]

        await viewModel.checkUnpaidAllowances()
        XCTAssertTrue(viewModel.hasUnpaidAllowances)

        viewModel.dismissUnpaidWarning()
        XCTAssertFalse(viewModel.showUnpaidWarning)
    }
    
    @MainActor
    private func createViewModelWithUnpaidDetector(unpaidDetector: UnpaidAllowanceDetectorService) -> HomeViewModel {
        return HomeViewModel(
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowanceCalculator: mockAllowanceCalculator,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            unpaidDetector: unpaidDetector
        )
    }

    // MARK: - #311 今月のコインは稼ぎ・連続は全記録から

    /// 先月の記録の日時（今月 1 日の前日の正午。常に先月に入る）
    private func previousMonthNoon() -> Date {
        let calendar = Calendar.current
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: Date()))!
        let lastDay = calendar.date(byAdding: .day, value: -1, to: startOfMonth)!
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: lastDay)!
    }

    @MainActor
    func testMonthlyAllowance_ignoresPayments() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let calendar = Calendar.current
        let now = Date()
        let month = calendar.component(.month, from: now)
        let year = calendar.component(.year, from: now)
        mockAllowanceCalculator.monthlyAllowance = 300
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 200, month: month, year: year, paidAt: now),
            AllowancePayment(id: UUID(), childId: child.id, amount: 50, month: month, year: year, paidAt: now)
        ]

        viewModel.selectChild(child)
        await viewModel.refreshDataTask?.value

        XCTAssertEqual(viewModel.monthlyAllowance, 300)
        XCTAssertEqual(viewModel.currentMonthEarnings, 300)

        mockAllowanceCalculator.monthlyAllowance = 350
        viewModel.refreshData()
        await viewModel.refreshDataTask?.value

        XCTAssertEqual(viewModel.monthlyAllowance, 350)
    }

    @MainActor
    func testConsecutiveDays_receivesPreviousMonthRecords() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let taskId = UUID()
        let thisMonth = HelpRecord(id: UUID(), childId: child.id, helpTaskId: taskId, recordedAt: Date())
        let lastMonth = HelpRecord(id: UUID(), childId: child.id, helpTaskId: taskId, recordedAt: previousMonthNoon())
        mockHelpRecordRepository.records = [thisMonth, lastMonth]

        viewModel.selectChild(child)
        await viewModel.refreshDataTask?.value

        let received = mockAllowanceCalculator.receivedConsecutiveDaysRecords?.map(\.id) ?? []
        XCTAssertTrue(received.contains(lastMonth.id))
    }

    @MainActor
    func testConsecutiveDays_receivesAllRecords_whenThisMonthAndTasksEmpty() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let lastMonth = HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: previousMonthNoon())
        mockHelpRecordRepository.records = [lastMonth]
        mockHelpTaskRepository.tasks = []

        viewModel.selectChild(child)
        await viewModel.refreshDataTask?.value

        let received = mockAllowanceCalculator.receivedConsecutiveDaysRecords?.map(\.id) ?? []
        XCTAssertTrue(received.contains(lastMonth.id))
    }
}

// MARK: - #149 家族の今月のまとめ

extension HomeViewModelTests {
    @MainActor
    func testLoadChildren_fillsFamilySummaryBeforeSelectingChild() async {
        let taro = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let hanako = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        mockChildRepository.children = [taro, hanako]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: taro.id, helpTaskId: UUID(), recordedAt: Date()),
            HelpRecord(id: UUID(), childId: taro.id, helpTaskId: UUID(), recordedAt: Date())
        ]
        mockAllowanceCalculator.monthlyAllowance = 30

        await viewModel.loadChildrenAsync()

        XCTAssertNil(viewModel.selectedChild)
        XCTAssertEqual(viewModel.familySummary.summary(for: taro.id)?.recordCount, 2)
        XCTAssertEqual(viewModel.familySummary.summary(for: hanako.id)?.recordCount, 0)
        XCTAssertEqual(viewModel.familySummary.totalCoins, 60)
    }

    /// 子どもを選んでいなくても、記録した後にホームへ戻ると家族のまとめが新しくなる
    @MainActor
    func testRefreshData_updatesFamilySummaryWithoutSelection() async {
        let taro = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        mockChildRepository.children = [taro]
        await viewModel.loadChildrenAsync()
        XCTAssertEqual(viewModel.familySummary.summary(for: taro.id)?.recordCount, 0)

        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: taro.id, helpTaskId: UUID(), recordedAt: Date())
        ]
        viewModel.refreshData()
        await viewModel.refreshSummaryTask?.value

        XCTAssertEqual(viewModel.familySummary.summary(for: taro.id)?.recordCount, 1)
    }

    @MainActor
    func testLoadChildren_clearsFamilySummaryWhenNoChildren() async {
        let taro = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        mockChildRepository.children = [taro]
        await viewModel.loadChildrenAsync()
        mockChildRepository.children = []
        await viewModel.loadChildrenAsync()

        XCTAssertEqual(viewModel.familySummary, .empty)
    }
}

// MARK: - Mock Classes

class MockAllowanceCalculator: AllowanceCalculator {
    var monthlyAllowance: Int = 0
    var consecutiveDays: Int = 0
    var receivedConsecutiveDaysRecords: [HelpRecord]?
    
    override func calculateMonthlyAllowance(records: [HelpRecord], tasks: [HelpTask]) -> Int {
        return monthlyAllowance
    }
    
    override func calculateMonthlyAllowance(records: [HelpRecord]) -> Int {
        return monthlyAllowance
    }
    
    override func calculateConsecutiveDays(records: [HelpRecord], today: Date) -> Int {
        receivedConsecutiveDaysRecords = records
        return consecutiveDays
    }
}

class MockUnpaidAllowanceDetectorService: UnpaidAllowanceDetectorService {
    var unpaidPeriods: [UnpaidPeriod] = []
    
    override func detectUnpaidPeriods(
        childId: UUID,
        helpRecords: [HelpRecord],
        payments: [AllowancePayment],
        tasks: [HelpTask],
        referenceDate: Date
    ) -> [UnpaidPeriod] {
        return unpaidPeriods.filter { $0.childId == childId }
    }
}