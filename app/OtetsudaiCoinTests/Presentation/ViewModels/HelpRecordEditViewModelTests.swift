import XCTest
@testable import OtetsudaiCoin

final class HelpRecordEditViewModelTests: XCTestCase {
    
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var viewModel: HelpRecordEditViewModel!
    private var helpRecord: HelpRecord!
    private var child: Child!
    
    @MainActor
    override func setUp() {
        super.setUp()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        helpRecord = HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: Date())
        viewModel = HelpRecordEditViewModel(
            helpRecord: helpRecord,
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository
        )
    }
    
    override func tearDown() {
        viewModel = nil
        helpRecord = nil
        child = nil
        mockHelpTaskRepository = nil
        mockHelpRecordRepository = nil
        super.tearDown()
    }
    
    @MainActor
    func testInitialization() {
        // Then
        XCTAssertEqual(viewModel.recordedDate, helpRecord.recordedAt)
        XCTAssertTrue(viewModel.availableTasks.isEmpty)
        XCTAssertNil(viewModel.selectedTask)
    }
    
    @MainActor
    func testLoadDataSuccess() async {
        // Given
        let task1 = HelpTask(id: helpRecord.helpTaskId, name: "食器洗い", isActive: true)
        let task2 = HelpTask(id: UUID(), name: "掃除", isActive: true)
        mockHelpTaskRepository.tasks = [task1, task2]
        
        // When
        viewModel.loadData()
        
        // 非同期処理の完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.availableTasks.count, 2)
        XCTAssertEqual(viewModel.selectedTask?.id, task1.id)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testLoadDataError() async {
        // Given
        mockHelpTaskRepository.shouldThrowError = true
        
        // When
        viewModel.loadData()
        
        // 非同期処理の完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertTrue(viewModel.availableTasks.isEmpty)
        XCTAssertNotNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testSaveChangesSuccess() async {
        // Given
        let newTask = HelpTask(id: UUID(), name: "掃除", isActive: true)
        viewModel.selectedTask = newTask
        // 過去の日時にする (#346: 未来の日は保存できない。+1 時間だと 23 時台に明日になる)
        let newDate = Date().addingTimeInterval(-3600)
        viewModel.recordedDate = newDate
        
        // MockHelpRecordRepositoryに元のレコードを追加
        mockHelpRecordRepository.records.append(helpRecord)
        
        // When
        viewModel.saveChanges()
        
        // 非同期処理の完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    // MARK: - #346 未来の日付を保存しない・12:00 にそろえる

    /// 固定した「今」(2026-12-02 10:00) と、その日の任意の時刻を作る
    private func fixedDate(dayOffset: Int, hour: Int) -> Date {
        let cal = Calendar.current
        let today = cal.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 0))!
        let day = cal.date(byAdding: .day, value: dayOffset, to: today)!
        return cal.date(byAdding: .hour, value: hour, to: day)!
    }

    @MainActor
    private func makeViewModel(now: Date, recordedAt: Date) -> (HelpRecordEditViewModel, HelpRecord) {
        let record = HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: recordedAt)
        mockHelpRecordRepository.records = [record]
        let vm = HelpRecordEditViewModel(
            helpRecord: record,
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            now: { now }
        )
        vm.selectedTask = HelpTask(id: record.helpTaskId, name: "食器洗い", isActive: true)
        return (vm, record)
    }

    @MainActor
    func testSaveChangesRejectsTomorrowAndKeepsRecord() async {
        // Given: 今は 12/2 10:00。昨日 12:00 の記録を、明日 12:00 に変えようとする
        let now = fixedDate(dayOffset: 0, hour: 10)
        let (vm, record) = makeViewModel(now: now, recordedAt: fixedDate(dayOffset: -1, hour: 12))
        vm.recordedDate = fixedDate(dayOffset: 1, hour: 12)

        // When
        vm.saveChanges()
        await waitUntil { !vm.isLoading }

        // Then: エラーになり、保存された記録は元の日のまま
        XCTAssertEqual(vm.errorMessage, String(localized: "未来の日付には変更できません"))
        XCTAssertNil(vm.successMessage)
        XCTAssertEqual(mockHelpRecordRepository.records.first?.recordedAt, record.recordedAt)
    }

    @MainActor
    func testSaveChangesNormalizesTodayMorningToNoon() async {
        // Given: 今日の 8:00 を選ぶ (記録画面からの記録はすべて 12:00)
        let now = fixedDate(dayOffset: 0, hour: 10)
        let (vm, _) = makeViewModel(now: now, recordedAt: fixedDate(dayOffset: -1, hour: 12))
        vm.recordedDate = fixedDate(dayOffset: 0, hour: 8)

        // When
        vm.saveChanges()
        await waitUntil { vm.successMessage != nil || vm.errorMessage != nil }

        // Then: 今日の 12:00 で保存される
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(mockHelpRecordRepository.records.first?.recordedAt, fixedDate(dayOffset: 0, hour: 12))
    }

    @MainActor
    func testSaveChangesAcceptsLaterTimeToday() async {
        // Given: 今 (10:00) より後の、今日の 23:00 を選ぶ。日で比べるので未来扱いしない
        let now = fixedDate(dayOffset: 0, hour: 10)
        let (vm, _) = makeViewModel(now: now, recordedAt: fixedDate(dayOffset: -3, hour: 12))
        vm.recordedDate = fixedDate(dayOffset: 0, hour: 23)

        // When
        vm.saveChanges()
        await waitUntil { vm.successMessage != nil || vm.errorMessage != nil }

        // Then: エラーにならず、今日の 12:00 で保存される
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(mockHelpRecordRepository.records.first?.recordedAt, fixedDate(dayOffset: 0, hour: 12))
    }

    @MainActor
    func testLatestSelectableDateCoversTodaysNoonBeforeNoon() {
        // Given: 今は 10:00。今日の記録は 12:00 で保存されている
        let now = fixedDate(dayOffset: 0, hour: 10)
        let (vm, record) = makeViewModel(now: now, recordedAt: fixedDate(dayOffset: 0, hour: 12))

        // Then: ピッカーの上限は今日の終わり。今日 12:00 の記録が上限を超えない (超えると値が引き下げられて「変更あり」になる)
        XCTAssertGreaterThanOrEqual(vm.latestSelectableDate, record.recordedAt)
        XCTAssertLessThan(vm.latestSelectableDate, fixedDate(dayOffset: 1, hour: 0))
    }

    @MainActor
    func testSaveChangesWithoutTask() {
        // Given: タスクが選択されていない状態
        
        // When
        viewModel.saveChanges()
        
        // Then
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.errorMessage, String(localized: "お手伝いタスクを選択してください"))
    }
    
    @MainActor
    func testDeleteRecordSuccess() async {
        // When
        viewModel.deleteRecord()
        
        // 非同期処理の完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // Then
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testHasChanges() {
        // Given
        let originalTask = HelpTask(id: helpRecord.helpTaskId, name: "食器洗い", isActive: true)
        let newTask = HelpTask(id: UUID(), name: "掃除", isActive: true)
        
        // When: 元のタスクを選択
        viewModel.selectedTask = originalTask
        
        // Then: 変更なし
        XCTAssertFalse(viewModel.hasChanges)
        
        // When: 新しいタスクを選択
        viewModel.selectedTask = newTask
        
        // Then: 変更あり
        XCTAssertTrue(viewModel.hasChanges)
        
        // When: 日時を変更
        viewModel.selectedTask = originalTask
        viewModel.recordedDate = Date().addingTimeInterval(3600)
        
        // Then: 変更あり
        XCTAssertTrue(viewModel.hasChanges)
    }
    
    @MainActor
    func testClearMessages() {
        // Given
        viewModel.setError("テストエラー")
        viewModel.setSuccess("テスト成功")
        
        // When
        viewModel.clearMessages()
        
        // Then
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNil(viewModel.successMessage)
    }
}
