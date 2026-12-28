import XCTest
@testable import OtetsudaiCoin

final class HelpHistoryViewModelTests: XCTestCase {
    
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var mockChildRepository: MockChildRepository!
    private var viewModel: HelpHistoryViewModel!
    
    @MainActor
    override func setUp() {
        super.setUp()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        mockChildRepository = MockChildRepository()
        viewModel = HelpHistoryViewModel(
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            childRepository: mockChildRepository
        )
    }
    
    override func tearDown() {
        viewModel = nil
        mockChildRepository = nil
        mockHelpTaskRepository = nil
        mockHelpRecordRepository = nil
        super.tearDown()
    }
    
    @MainActor
    func testSelectChild() {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        
        // When
        viewModel.selectChild(child)
        
        // Then
        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
    }
    
    @MainActor
    func testSelectPeriod() {
        // When
        viewModel.selectPeriod(.thisWeek)

        // Then
        XCTAssertEqual(viewModel.selectedPeriod, .thisWeek)
    }

    // #32: 過去日付登録された記録が初期表示で見えない問題を防ぐため、デフォルトを過去3か月にする
    @MainActor
    func testDefaultSelectedPeriodIsLast3Months() {
        XCTAssertEqual(viewModel.selectedPeriod, .last3Months)
    }

    // #32: init 内で勝手に loadInitialData() が走らないこと（View 側 .task から明示的に呼ぶ設計）
    @MainActor
    func testInitDoesNotAutoLoadInitialData() async {
        // Given: mock に子供を仕込んだ状態でも、init 単独では auto-load されないこと
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        mockChildRepository.children = [child]

        let freshViewModel = HelpHistoryViewModel(
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            childRepository: mockChildRepository
        )

        // 旧設計なら init 内の Task { await loadInitialData() } が動いて selectedChild がセットされる
        try? await Task.sleep(nanoseconds: 100_000_000) // allow-fixed-wait: 読み込みが「起きないこと」の確認

        // Then: selectedChild は nil のまま（View 側で明示的に loadInitialData() を呼ぶ責務）
        XCTAssertNil(freshViewModel.selectedChild)
        XCTAssertTrue(freshViewModel.helpRecords.isEmpty)
    }
    
    // #310: 履歴の 1 行の額は、記録した時の単価。無ければ今の単価
    func testEarnedCoinsUsesRecordRateThenCurrentRate() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お皿洗い", isActive: true, coinRate: 20)
        func row(coinRate: Int?) -> HelpRecordWithDetails {
            HelpRecordWithDetails(
                helpRecord: HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: Date(), coinRate: coinRate),
                child: child,
                task: task
            )
        }

        XCTAssertEqual(row(coinRate: 5).earnedCoins, 5)
        XCTAssertEqual(row(coinRate: nil).earnedCoins, 20)
    }

    @MainActor
    func testLoadHelpHistoryWithNoChild() {
        // Given: 子供が選択されていない状態
        
        // When
        viewModel.loadHelpHistory()
        
        // Then: ローディングが開始されない
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertTrue(viewModel.helpRecords.isEmpty)
    }
    
    @MainActor
    func testLoadHelpHistorySuccess() async {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "食器洗い", isActive: true)
        let record = HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: Date())
        
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [record]
        
        viewModel.selectChild(child)
        
        // When
        viewModel.loadHelpHistory()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.helpRecords.count, 1)
        XCTAssertEqual(viewModel.helpRecords.first?.helpRecord.id, record.id)
        XCTAssertEqual(viewModel.helpRecords.first?.child.id, child.id)
        XCTAssertEqual(viewModel.helpRecords.first?.task.id, task.id)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testLoadHelpHistoryError() async {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        mockHelpRecordRepository.shouldThrowError = true
        
        viewModel.selectChild(child)
        
        // When
        viewModel.loadHelpHistory()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertTrue(viewModel.helpRecords.isEmpty)
        XCTAssertNotNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testDeleteRecord() async {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "食器洗い", isActive: true)
        let record = HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: Date())
        
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [record]
        
        viewModel.selectChild(child)
        viewModel.loadHelpHistory()
        
        // When
        viewModel.deleteRecord(record.id)
        
        // 非同期処理の完了を待機
        await waitUntil { self.mockHelpRecordRepository.records.isEmpty }
        
        // Then
        XCTAssertTrue(mockHelpRecordRepository.records.isEmpty)
    }
    
    @MainActor
    func testClearErrorMessage() {
        // Given
        viewModel.errorMessage = "テストエラー"
        
        // When
        viewModel.errorMessage = nil
        
        // Then
        XCTAssertNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testHelpRecordWithDetailsEarnedCoins() {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "食器洗い", isActive: true, coinRate: 150)
        let record = HelpRecord(id: UUID(), childId: child.id, helpTaskId: task.id, recordedAt: Date())
        
        // When
        let recordWithDetails = HelpRecordWithDetails(helpRecord: record, child: child, task: task)
        
        // Then
        XCTAssertEqual(recordWithDetails.earnedCoins, 150)
    }
    
    @MainActor
    func testHistoryPeriodDateRanges() {
        let calendar = Calendar.current
        let now = Date()
        
        // 今週のテスト
        let thisWeekRange = HistoryPeriod.thisWeek.dateRange(now: now)
        XCTAssertTrue(thisWeekRange.lowerBound <= now)
        XCTAssertTrue(thisWeekRange.upperBound > now)
        
        // 今月のテスト
        let thisMonthRange = HistoryPeriod.thisMonth.dateRange(now: now)
        let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
        XCTAssertTrue(Calendar.current.isDate(thisMonthRange.lowerBound, inSameDayAs: startOfMonth))
        
        // 過去3か月のテスト
        let last3MonthsRange = HistoryPeriod.last3Months.dateRange(now: now)
        XCTAssertTrue(last3MonthsRange.lowerBound < thisMonthRange.lowerBound)
        
        // 全期間のテスト
        let allRange = HistoryPeriod.all.dateRange(now: now)
        XCTAssertTrue(allRange.lowerBound < last3MonthsRange.lowerBound)
    }

    // MARK: - 今日の記録が午前中にも期間に入る (#333)

    /// 記録画面からの記録は、その日の 12:00 で保存される (`RecordViewModel.normalizeToNoon`)。
    /// 期間の終わりが「今の時刻」だと、午前中は今日の記録が履歴に出ない。
    /// 実行日に依存しないよう、日付は 2026-06-15 に固定する。
    private func fixedDate(day: Int, hour: Int, minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))!
    }

    func testContains_todayNoonRecordIsIncludedInTheMorning() {
        let morning = fixedDate(day: 15, hour: 8)
        let todayNoon = fixedDate(day: 15, hour: 12)

        for period in HistoryPeriod.allCases {
            XCTAssertTrue(
                period.dateRange(now: morning).contains(todayNoon),
                "\(period.rawValue): 8:00 の時点で、今日の 12:00 に保存した記録が期間に入る"
            )
        }
    }

    func testContains_tomorrowIsExcluded() {
        let morning = fixedDate(day: 15, hour: 8)
        let startOfTomorrow = fixedDate(day: 16, hour: 0)
        let tomorrowNoon = fixedDate(day: 16, hour: 12)

        for period in HistoryPeriod.allCases {
            XCTAssertFalse(
                period.dateRange(now: morning).contains(startOfTomorrow),
                "\(period.rawValue): 明日の 0:00 は期間に入らない"
            )
            XCTAssertFalse(
                period.dateRange(now: morning).contains(tomorrowNoon),
                "\(period.rawValue): 明日の記録は期間に入らない"
            )
        }
    }

    func testContains_startOfPeriodIsIncluded() {
        let now = fixedDate(day: 15, hour: 8)
        let startOfMonth = fixedDate(day: 1, hour: 0)

        XCTAssertTrue(HistoryPeriod.thisMonth.dateRange(now: now).contains(startOfMonth), "今月の 1 日 0:00 は今月に入る")
        XCTAssertFalse(
            HistoryPeriod.thisMonth.dateRange(now: now).contains(startOfMonth.addingTimeInterval(-1)),
            "前月の最後の 1 秒は今月に入らない"
        )
    }
}