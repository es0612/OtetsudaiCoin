import XCTest
import Observation
import os
@testable import OtetsudaiCoin

final class RecordViewModelTests: XCTestCase {
    private var viewModel: RecordViewModel!
    private var mockChildRepository: MockChildRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockSoundService: MockSoundService!
    private var mockHaptic: MockHapticFeedbackProvider!
    private var fakeFeedbackSettings: FakeFeedbackSettingsService!

    @MainActor
    override func setUp() {
        super.setUp()
        mockChildRepository = MockChildRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockSoundService = MockSoundService()
        mockHaptic = MockHapticFeedbackProvider()
        fakeFeedbackSettings = FakeFeedbackSettingsService()

        viewModel = RecordViewModel(
            childRepository: mockChildRepository,
            helpTaskRepository: mockHelpTaskRepository,
            helpRecordRepository: mockHelpRecordRepository,
            soundService: mockSoundService,
            hapticFeedback: mockHaptic,
            feedbackSettings: fakeFeedbackSettings
        )
    }

    override func tearDown() {
        viewModel = nil
        fakeFeedbackSettings = nil
        mockHaptic = nil
        mockSoundService = nil
        mockHelpRecordRepository = nil
        mockHelpTaskRepository = nil
        mockChildRepository = nil
        super.tearDown()
    }
    
    @MainActor
    func testInitialState() {
        XCTAssertTrue(viewModel.availableChildren.isEmpty)
        XCTAssertTrue(viewModel.availableTasks.isEmpty)
        XCTAssertNil(viewModel.selectedChild)
        XCTAssertNil(viewModel.selectedTask)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNil(viewModel.successMessage)
    }
    
    @MainActor
    func testLoadDataSuccess() async {
        let expectedChildren = [
            Child(id: UUID(), name: "太郎", themeColor: "#FF5733"),
            Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        ]
        let expectedTasks = [
            HelpTask(id: UUID(), name: "下の子の面倒を見る", isActive: true),
            HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true),
            HelpTask(id: UUID(), name: "食器を片付ける", isActive: false)
        ]
        mockChildRepository.children = expectedChildren
        mockHelpTaskRepository.tasks = expectedTasks
        
        viewModel.loadData()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        XCTAssertEqual(viewModel.availableChildren.count, 2)
        XCTAssertEqual(viewModel.availableTasks.count, 2) // アクティブなタスクのみ
        XCTAssertTrue(viewModel.availableTasks.allSatisfy { $0.isActive })
        XCTAssertEqual(viewModel.selectedChild?.name, "太郎") // 最初の子供が自動選択される
    }
    
    @MainActor
    func testLoadDataFailure() async {
        mockHelpTaskRepository.shouldThrowError = true
        
        viewModel.loadData()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        XCTAssertNotNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testSelectChild() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        
        viewModel.selectChild(child)
        
        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
        XCTAssertEqual(viewModel.selectedChild?.name, "太郎")
    }
    
    @MainActor
    func testSelectTask() {
        let task = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true)
        
        viewModel.selectTask(task)
        
        XCTAssertEqual(viewModel.selectedTask?.id, task.id)
        XCTAssertEqual(viewModel.selectedTask?.name, "お風呂を入れる")
    }
    
    @MainActor
    func testRecordHelpSuccess() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true)
        
        viewModel.selectChild(child)
        viewModel.selectTask(task)
        
        viewModel.recordHelp()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        // 記録後の状態確認
        XCTAssertEqual(viewModel.successMessage, String(localized: "お手伝いを記録しました！"))
        XCTAssertNil(viewModel.selectedTask)
        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        XCTAssertEqual(mockHelpRecordRepository.records.first?.childId, child.id)
        XCTAssertEqual(mockHelpRecordRepository.records.first?.helpTaskId, task.id)
    }
    
    @MainActor
    func testRecordHelpWithoutChildSelection() {
        let task = HelpTask(id: UUID(), name: "お風呝を入れる", isActive: true)
        viewModel.selectTask(task)
        
        viewModel.recordHelp()
        
        XCTAssertEqual(viewModel.errorMessage, String(localized: "お子様を選択してください"))
    }

    @MainActor
    func testRecordHelpWithoutTaskSelection() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectChild(child)

        viewModel.recordHelp()

        XCTAssertEqual(viewModel.errorMessage, String(localized: "お手伝いタスクを選択してください"))
    }
    
    @MainActor
    func testRecordHelpFailure() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true)
        
        viewModel.selectChild(child)
        viewModel.selectTask(task)
        
        mockHelpRecordRepository.shouldThrowError = true
        
        viewModel.recordHelp()
        
        // @Observableでの非同期処理完了を待機
        await waitUntil { !self.viewModel.isLoading }
        
        XCTAssertNotNil(viewModel.errorMessage)
    }
    
    @MainActor
    func testClearMessages() {
        viewModel.setError("テストエラー")
        viewModel.setSuccess("テスト成功")

        viewModel.clearMessages()

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNil(viewModel.successMessage)
    }

    // MARK: - 記録日（過去日付登録機能）

    @MainActor
    func testRecordedDateDefaultsToToday() {
        XCTAssertTrue(
            Calendar.current.isDateInToday(viewModel.recordedDate),
            "ViewModel 初期化時の recordedDate が今日でない: \(viewModel.recordedDate)"
        )
    }

    @MainActor
    func testRecordedDateResetsToTodayOnNewViewModelInstance() {
        let pastDate = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        viewModel.recordedDate = pastDate

        let newViewModel = RecordViewModel(
            childRepository: mockChildRepository,
            helpTaskRepository: mockHelpTaskRepository,
            helpRecordRepository: mockHelpRecordRepository,
            soundService: mockSoundService
        )

        XCTAssertTrue(
            Calendar.current.isDateInToday(newViewModel.recordedDate),
            "新 ViewModel の recordedDate が今日でない: \(newViewModel.recordedDate)"
        )
    }

    @MainActor
    func testRecordHelpUsesRecordedDateSnappedToNoon() async {
        let pastDate = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true)

        viewModel.selectChild(child)
        viewModel.selectTask(task)
        viewModel.recordedDate = pastDate

        viewModel.recordHelp()

        await waitUntil { !self.viewModel.isLoading }

        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        let saved = mockHelpRecordRepository.records.first!

        let cal = Calendar.current
        XCTAssertTrue(
            cal.isDate(saved.recordedAt, inSameDayAs: pastDate),
            "保存された日付が選択日と異なる: saved=\(saved.recordedAt), expected=\(pastDate)"
        )
        let comps = cal.dateComponents([.hour, .minute, .second], from: saved.recordedAt)
        XCTAssertEqual(comps.hour, 12, "時刻が 12:00 にスナップされていない")
        XCTAssertEqual(comps.minute, 0, "分が 0 にスナップされていない")
        XCTAssertEqual(comps.second, 0, "秒が 0 にスナップされていない")
    }

    @MainActor
    func testRecordedDatePersistsAcrossMultipleRecords() async {
        let pastDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task1 = HelpTask(id: UUID(), name: "皿洗い", isActive: true)
        let task2 = HelpTask(id: UUID(), name: "洗濯", isActive: true)

        // 記録通知に伴って発火する loadData() で selectedChild が nil 化されないよう、
        // mock repositories に同じ child/task を seed しておく
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task1, task2]

        viewModel.selectChild(child)
        viewModel.recordedDate = pastDate
        viewModel.selectTask(task1)
        viewModel.recordHelp()

        // 1 件目の保存完了を records.count で堅牢に待機
        await waitUntil(timeout: 2.0) {
            self.mockHelpRecordRepository.records.count == 1
        }
        XCTAssertEqual(mockHelpRecordRepository.records.count, 1, "1 件目の保存が完了していない")

        // 2 回目の選択と記録
        viewModel.selectTask(task2)
        viewModel.recordHelp()

        await waitUntil(timeout: 2.0) {
            self.mockHelpRecordRepository.records.count == 2
        }

        XCTAssertEqual(mockHelpRecordRepository.records.count, 2)
        let cal = Calendar.current
        for (index, record) in mockHelpRecordRepository.records.enumerated() {
            XCTAssertTrue(
                cal.isDate(record.recordedAt, inSameDayAs: pastDate),
                "\(index + 1) 件目の日付が異なる: \(record.recordedAt)"
            )
        }
        XCTAssertTrue(
            cal.isDate(viewModel.recordedDate, inSameDayAs: pastDate),
            "recordedDate が記録後にリセットされている: \(viewModel.recordedDate)"
        )
    }
    
    // TODO: 効果音テストは後で修正する
    /*
    func testRecordHelpWithSoundEffect() async {
        // Given: MockSoundServiceの状態をリセット
        mockSoundService.playCoinEarnSoundCalled = false
        mockSoundService.playTaskCompleteSoundCalled = false
        mockSoundService.playErrorSoundCalled = false
        
        // 子供とタスクを設定
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お風呂を掃除する", isActive: true)
        
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task]
        
        await viewModel.loadData()
        viewModel.selectChild(child)
        viewModel.selectTask(task)
        
        // When: お手伝いを記録
        await viewModel.recordHelp()
        
        // Then: 効果音が再生されることを確認
        XCTAssertTrue(mockSoundService.playCoinEarnSoundCalled, "コイン獲得音が再生されていません")
        XCTAssertTrue(mockSoundService.playTaskCompleteSoundCalled, "タスク完了音が再生されていません")
    }
    
    func testRecordHelpWithSoundError() async {
        // Given: 効果音エラーを設定
        mockSoundService.shouldThrowError = true
        
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お風呂を掃除する", isActive: true)
        
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task]
        
        await viewModel.loadData()
        viewModel.selectChild(child)
        viewModel.selectTask(task)
        
        // When: お手伝いを記録（効果音エラー）
        await viewModel.recordHelp()
        
        // Then: 記録は成功し、エラー音が再生されることを確認
        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        XCTAssertTrue(mockSoundService.playErrorSoundCalled)
    }
    */

    // MARK: - #364 消した・無効にしたお手伝いを選んだままにしない

    /// 子ども 1 人・お手伝い 2 件を読み込んだ状態にする
    @MainActor
    private func loadWithTwoTasks() async -> (dishes: HelpTask, bath: HelpTask) {
        let dishes = HelpTask(id: UUID(), name: "お皿洗い", isActive: true, coinRate: 10)
        let bath = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true, coinRate: 20)
        mockChildRepository.children = [Child(id: UUID(), name: "太郎", themeColor: "#FF5733")]
        mockHelpTaskRepository.tasks = [dishes, bath]
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }
        return (dishes, bath)
    }

    @MainActor
    func test_loadData_selectedTaskDeleted_clearsSelection() async {
        let (dishes, bath) = await loadWithTwoTasks()
        viewModel.selectTask(dishes)

        mockHelpTaskRepository.tasks = [bath]   // 設定で「お皿洗い」を削除
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertNil(viewModel.selectedTask)
    }

    @MainActor
    func test_loadData_selectedTaskDeactivated_clearsSelection() async {
        let (dishes, bath) = await loadWithTwoTasks()
        viewModel.selectTask(dishes)

        mockHelpTaskRepository.tasks = [dishes.deactivate(), bath]   // 設定で無効にした
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertNil(viewModel.selectedTask)
    }

    @MainActor
    func test_loadData_selectedTaskEdited_keepsSelectionWithNewValues() async {
        let (dishes, bath) = await loadWithTwoTasks()
        viewModel.selectTask(dishes)

        // 設定で名前と単価を変えた。選んだままにし、バーと演出には新しい値を出す
        let edited = HelpTask(id: dishes.id, name: "食器洗い", isActive: true, coinRate: 30)
        mockHelpTaskRepository.tasks = [edited, bath]
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        // HelpTask の == は id だけを比べるので、値は 1 つずつ確かめる
        XCTAssertEqual(viewModel.selectedTask?.id, dishes.id)
        XCTAssertEqual(viewModel.selectedTask?.name, "食器洗い")
        XCTAssertEqual(viewModel.selectedTask?.coinRate, 30)
    }

    @MainActor
    func test_loadData_selectedTaskEdited_notifiesObservers() async {
        // 値が新しくなっても、画面 (下のバー) に変更が伝わらなければ古い名前・単価が出たままになる。
        // HelpTask の == は id だけを比べ、@Observable は「等しい値」の代入を通知しない
        let (dishes, bath) = await loadWithTwoTasks()
        viewModel.selectTask(dishes)
        mockHelpTaskRepository.tasks = [HelpTask(id: dishes.id, name: "食器洗い", isActive: true, coinRate: 30), bath]

        let fired = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking {
            _ = viewModel.selectedTask
        } onChange: {
            fired.withLock { $0 = true }
        }
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertTrue(fired.withLock { $0 }, "selectedTask の中身の変更が Observation で通知されていない")
    }

    @MainActor
    func test_loadData_taskRateEdited_updatesAvailableTasksValues() async {
        let (dishes, bath) = await loadWithTwoTasks()

        // 設定で単価だけを変えた (#366)。一覧のカードにも新しい単価を出す
        mockHelpTaskRepository.tasks = [HelpTask(id: dishes.id, name: dishes.name, isActive: true, coinRate: 30), bath]
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertEqual(viewModel.availableTasks.map(\.coinRate), [30, bath.coinRate])
    }

    @MainActor
    func test_loadData_taskRateEdited_notifiesAvailableTasksObservers() async {
        // 選んでいないお手伝いの単価だけを変えても、一覧の変更が画面に伝わること (#366)。
        // HelpTask の == は id だけを比べ、@Observable は「等しい値」の代入を通知しない
        let (dishes, bath) = await loadWithTwoTasks()
        mockHelpTaskRepository.tasks = [HelpTask(id: dishes.id, name: dishes.name, isActive: true, coinRate: 30), bath]

        let fired = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking {
            _ = viewModel.availableTasks
        } onChange: {
            fired.withLock { $0 = true }
        }
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertTrue(fired.withLock { $0 }, "availableTasks の中身の変更が Observation で通知されていない")
    }

    @MainActor
    func test_hasSameContents_comparesEveryShownField() {
        let id = UUID()
        let base = HelpTask(id: id, name: "お皿洗い", isActive: true, coinRate: 10, sortOrder: 0, icon: "🍽️")
        XCTAssertTrue(RecordViewModel.hasSameContents([base], [base]))
        XCTAssertFalse(RecordViewModel.hasSameContents([base], [HelpTask(id: id, name: "食器洗い", isActive: true, coinRate: 10, sortOrder: 0, icon: "🍽️")]))
        XCTAssertFalse(RecordViewModel.hasSameContents([base], [HelpTask(id: id, name: "お皿洗い", isActive: true, coinRate: 30, sortOrder: 0, icon: "🍽️")]))
        XCTAssertFalse(RecordViewModel.hasSameContents([base], [HelpTask(id: id, name: "お皿洗い", isActive: true, coinRate: 10, sortOrder: 1, icon: "🍽️")]))
        XCTAssertFalse(RecordViewModel.hasSameContents([base], [HelpTask(id: id, name: "お皿洗い", isActive: true, coinRate: 10, sortOrder: 0, icon: "🛁")]))
        XCTAssertFalse(RecordViewModel.hasSameContents([base], []))
    }

    @MainActor
    func test_loadData_bulkSelectedTaskDeleted_keepsOnlyRemainingIds() async {
        let (dishes, bath) = await loadWithTwoTasks()
        viewModel.toggleBulkMode()
        viewModel.toggleTaskSelection(dishes)
        viewModel.toggleTaskSelection(bath)

        mockHelpTaskRepository.tasks = [bath]   // 設定で「お皿洗い」を削除
        viewModel.loadData()
        await waitUntil { !self.viewModel.isLoading }

        // カードが画面から消えたものは、選択にも残さない (残ると外せない)
        XCTAssertEqual(viewModel.selectedTaskIds, [bath.id])
    }

    // MARK: - #69 Bulk Record Tests

    @MainActor
    func test_toggleBulkMode_resetsSelections() {
        // Given: 1 件モードで何かしら選択済み
        let task = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 10)
        viewModel.selectedTask = task
        XCTAssertFalse(viewModel.isBulkMode)

        // When: 一括モードに切替
        viewModel.toggleBulkMode()

        // Then: bulk mode on、selectedTask は nil、selectedTaskIds は empty
        XCTAssertTrue(viewModel.isBulkMode)
        XCTAssertNil(viewModel.selectedTask)
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)

        // When: 一括モードで何か選択して 1 件モードに戻す
        viewModel.selectedTaskIds.insert(task.id)
        viewModel.toggleBulkMode()

        // Then: bulk mode off、両 selection 空に
        XCTAssertFalse(viewModel.isBulkMode)
        XCTAssertNil(viewModel.selectedTask)
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
    }

    @MainActor
    func test_selectChild_resetsBulkSelection() {
        // Given: 一括モードで複数選択済み
        let child1 = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let child2 = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [UUID(), UUID(), UUID()]
        viewModel.selectChild(child1)
        XCTAssertEqual(viewModel.selectedTaskIds.count, 3)

        // When: 別の child に切替
        viewModel.selectChild(child2)

        // Then: selectedTaskIds が空になる
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
        XCTAssertEqual(viewModel.selectedChild?.id, child2.id)
    }

    @MainActor
    func test_recordBulkHelp_partialFailure_failedRemain() async {
        // Given: 3 件選択、うち中央 1 件 (t2) のみ save 失敗
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let t2 = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        let t3 = HelpTask(id: UUID(), name: "C", isActive: true, coinRate: 30)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1, t2, t3]
        // 一部成功の後の読み直し (notify → loadData) は、一覧に無い選択を外す (#364)。
        // 実アプリと同じく、リポジトリにも同じお手伝いを置く
        mockHelpTaskRepository.tasks = [t1, t2, t3]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id, t2.id, t3.id]
        mockHelpRecordRepository.failingHelpTaskIds = [t2.id]

        // When
        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // Then: 2 件保存、失敗 1 件のみ selectedTaskIds に残る、合計コイン 40
        XCTAssertEqual(mockHelpRecordRepository.records.count, 2)
        XCTAssertEqual(viewModel.selectedTaskIds, [t2.id])
        XCTAssertEqual(viewModel.lastRecordedCoinValue, 40)
        XCTAssertNotNil(viewModel.successMessage)
    }

    @MainActor
    func test_recordBulkHelp_allFailed() async {
        // Given: 2 件選択、全件 save 失敗
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let t2 = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1, t2]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id, t2.id]
        mockHelpRecordRepository.shouldThrowError = true

        // When
        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // Then: 0 件保存、選択は全て残る、error メッセージ
        XCTAssertEqual(mockHelpRecordRepository.records.count, 0)
        XCTAssertEqual(viewModel.selectedTaskIds, [t1.id, t2.id])
        XCTAssertEqual(viewModel.lastRecordedCoinValue, 0)
        XCTAssertNil(viewModel.successMessage)
        XCTAssertNotNil(viewModel.errorMessage)
    }

    @MainActor
    func test_recordBulkHelp_singleSuccess_usesPluralOneVariation() async {
        // Given: 1 件のみ選択 → 成功
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id]

        // When
        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // Then: success message に count=1 が反映され、ja sourceLanguage のため
        // "1 件記録しました！" (variations 未定義のため interpolation 経由でも他キーは使われる)
        // count=1 でも "1" の文字列が含まれることを担保 (plural 違反でない文言を確認)
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertTrue(viewModel.successMessage?.contains("1") ?? false)
    }

    @MainActor
    func test_recordBulkHelp_partialFailure_setsWarningMessage() async {
        // Given
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let t2 = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1, t2]
        mockHelpTaskRepository.tasks = [t1, t2]   // 一部成功の後の読み直しに備える (#364)
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id, t2.id]
        mockHelpRecordRepository.failingHelpTaskIds = [t1.id]

        // When
        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // Then
        XCTAssertNotNil(viewModel.warningMessage)
        XCTAssertTrue(viewModel.warningMessage?.contains("1") ?? false)
    }

    @MainActor
    func test_recordBulkHelp_allSuccess() async {
        // Given: child 選択済み、tasks 3 件選択 (coinRate 10/20/30)
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let t2 = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        let t3 = HelpTask(id: UUID(), name: "C", isActive: true, coinRate: 30)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1, t2, t3]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id, t2.id, t3.id]

        // When
        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // Then: 3 件保存、selectedTaskIds 空、合計 60 コイン、success メッセージ
        XCTAssertEqual(mockHelpRecordRepository.records.count, 3)
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
        XCTAssertEqual(viewModel.lastRecordedCoinValue, 60)
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - #366 一括モードで、保存前の確認に当たったときの文言

    /// 一括モードで 2 件 (A・B) を選んだ状態を作る。リポジトリにも同じ 2 件を置く
    /// (読み直しが選択を外したのか、一括の処理が外したのかを混同しないため)
    @MainActor
    private func selectTwoTasksInBulkMode() -> (a: HelpTask, b: HelpTask) {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let a = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let b = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [a, b]
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [a, b]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [a.id, b.id]
        return (a, b)
    }

    @MainActor
    func test_recordBulkHelp_allTasksNotFound_asksToSelectAgain() async {
        let (a, b) = selectTwoTasksInBulkMode()
        mockHelpRecordRepository.saveErrorsByHelpTaskId = [
            a.id: HelpRecordRepositoryError.helpTaskNotFound,
            b.id: HelpRecordRepositoryError.helpTaskNotFound
        ]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // 1 件モードと同じ文言で選び直しを促し、もう記録できないお手伝いは選択から外す
        XCTAssertEqual(viewModel.errorMessage, HelpRecordRepositoryError.helpTaskNotFound.errorDescription)
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
    }

    @MainActor
    func test_recordBulkHelp_childNotFound_asksToSelectChild() async {
        let (a, b) = selectTwoTasksInBulkMode()
        mockHelpRecordRepository.saveErrorsByHelpTaskId = [
            a.id: HelpRecordRepositoryError.childNotFound,
            b.id: HelpRecordRepositoryError.childNotFound
        ]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(viewModel.errorMessage, HelpRecordRepositoryError.childNotFound.errorDescription)
        XCTAssertEqual(viewModel.selectedTaskIds, [a.id, b.id], "お手伝いは選んだまま、子どもだけ選び直せる")
    }

    @MainActor
    func test_recordBulkHelp_allFailedForMixedReasons_keepsOnlyRetryableSelected() async {
        let (a, b) = selectTwoTasksInBulkMode()
        mockHelpRecordRepository.saveErrorsByHelpTaskId = [a.id: HelpRecordRepositoryError.helpTaskNotFound]
        mockHelpRecordRepository.failingHelpTaskIds = [b.id]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(viewModel.errorMessage, String(localized: "記録に失敗しました"))
        XCTAssertEqual(viewModel.selectedTaskIds, [b.id])
    }

    @MainActor
    func test_recordBulkHelp_partialTaskNotFound_doesNotAskToRetry() async {
        let (a, _) = selectTwoTasksInBulkMode()
        mockHelpRecordRepository.saveErrorsByHelpTaskId = [a.id: HelpRecordRepositoryError.helpTaskNotFound]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // もう一度タップしても記録できないので、「もう一度」とは言わない
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertEqual(viewModel.warningMessage, String(localized: "\(1) 件は今は使えないお手伝いのため、記録できませんでした"))
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
    }

    @MainActor
    func test_recordBulkHelp_partialMixedFailures_showsBothReasons() async {
        let (a, b) = selectTwoTasksInBulkMode()
        let c = HelpTask(id: UUID(), name: "C", isActive: true, coinRate: 30)
        mockHelpTaskRepository.tasks.append(c)
        viewModel.availableTasks.append(c)
        viewModel.selectedTaskIds.insert(c.id)
        mockHelpRecordRepository.saveErrorsByHelpTaskId = [a.id: HelpRecordRepositoryError.helpTaskNotFound]
        mockHelpRecordRepository.failingHelpTaskIds = [b.id]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        let retry = String(localized: "\(1) 件失敗、もう一度タップしてください")
        let unavailable = String(localized: "\(1) 件は今は使えないお手伝いのため、記録できませんでした")
        XCTAssertEqual(viewModel.warningMessage, "\(retry)\n\(unavailable)")
        XCTAssertEqual(viewModel.selectedTaskIds, [b.id])
        XCTAssertEqual(viewModel.lastRecordedCoinValue, 30)
    }

    // MARK: - #73 existingRecordCounts

    @MainActor
    func test_existingRecordCounts_initiallyEmpty() {
        XCTAssertEqual(viewModel.existingRecordCounts, [:])
    }

    @MainActor
    func test_existingRecordCount_returnsZeroForUnknownTask() {
        let unknownId = UUID()
        XCTAssertEqual(viewModel.existingRecordCount(for: unknownId), 0)
    }

    @MainActor
    func test_loadExistingCounts_noSelectedChild_clearsMap() {
        // Given: 何らかの count が事前に残っている、selectedChild = nil
        viewModel.existingRecordCounts = [UUID(): 5]

        // When (selectedChild == nil の場合は同期的に [:] にする実装のため、await 不要)
        viewModel.loadExistingCountsForCurrentDateAndChild()

        // Then
        XCTAssertEqual(viewModel.existingRecordCounts, [:])
    }

    @MainActor
    func test_loadExistingCounts_filtersBySelectedChildAndDate() async {
        // Given: 2 子供 × 同日同タスク × 異日同タスク を含む record 群
        let childA = Child(id: UUID(), name: "A", themeColor: "#FF5733")
        let childB = Child(id: UUID(), name: "B", themeColor: "#33FF57")
        let task1 = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 10)
        let task2 = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 5)

        let today = Calendar.current.startOfDay(for: Date())
        let noon = Calendar.current.date(byAdding: .hour, value: 12, to: today)!
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: noon)!

        mockChildRepository.children = [childA, childB]
        mockHelpTaskRepository.tasks = [task1, task2]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task1.id, recordedAt: noon),       // 対象
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task1.id, recordedAt: noon),       // 対象
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task2.id, recordedAt: noon),       // 対象 (別 task)
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task1.id, recordedAt: noon),       // 除外 (別 child)
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task1.id, recordedAt: yesterday),  // 除外 (別日)
        ]

        viewModel.selectedChild = childA
        viewModel.recordedDate = noon

        // When
        viewModel.loadExistingCountsForCurrentDateAndChild()
        // Task が cancel 制御込みで async に走るので、結果反映を条件待ち
        await waitUntil(timeout: 2.0) { self.viewModel.existingRecordCount(for: task1.id) == 2 }

        // Then
        XCTAssertEqual(viewModel.existingRecordCount(for: task1.id), 2)
        XCTAssertEqual(viewModel.existingRecordCount(for: task2.id), 1)
    }

    @MainActor
    func test_selectChild_triggersCountReload() async {
        // Given: child A と child B、それぞれ別の record
        let childA = Child(id: UUID(), name: "A", themeColor: "#FF5733")
        let childB = Child(id: UUID(), name: "B", themeColor: "#33FF57")
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 10)

        let noon = Calendar.current.date(byAdding: .hour, value: 12, to: Calendar.current.startOfDay(for: Date()))!
        mockChildRepository.children = [childA, childB]
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon),
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task.id, recordedAt: noon),
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task.id, recordedAt: noon),
        ]

        viewModel.selectedChild = childA
        viewModel.recordedDate = noon
        viewModel.loadExistingCountsForCurrentDateAndChild()
        await waitUntil(timeout: 2.0) { self.viewModel.existingRecordCount(for: task.id) == 1 }

        // When: child B に切り替え
        viewModel.selectChild(childB)

        // Then: count map が child B のものに更新
        await waitUntil(timeout: 2.0) { self.viewModel.existingRecordCount(for: task.id) == 2 }
        XCTAssertEqual(viewModel.existingRecordCount(for: task.id), 2)
    }

    @MainActor
    func test_recordHelpSuccess_updatesCountViaObserver() async {
        // Given: 初期 record なし、child と task を選択済み
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 10)
        mockChildRepository.children = [child]
        mockHelpTaskRepository.tasks = [task]

        viewModel.loadData()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }
        viewModel.selectTask(task)
        XCTAssertEqual(viewModel.existingRecordCount(for: task.id), 0)

        // When: 1 件 recordHelp
        viewModel.recordHelp()

        // observer chain (recordHelp → notify → loadData → loadCounts) は
        // 多段の Task switch を経由するため、固定 sleep ではなく条件待ち
        await waitUntil(timeout: 3.0) { self.viewModel.existingRecordCount(for: task.id) == 1 }

        // Then: count map が +1 されている
        XCTAssertEqual(viewModel.existingRecordCount(for: task.id), 1)
    }

    // MARK: - #84 recordedDays (記録がある日の集合)

    @MainActor
    func test_recordedDays_initiallyEmpty() {
        XCTAssertEqual(viewModel.recordedDays, [])
    }

    @MainActor
    func test_loadRecordedDays_noSelectedChild_clearsSet() {
        // Given: 何か入っている / selectedChild = nil
        viewModel.recordedDays = [1, 2, 3]
        viewModel.selectedChild = nil

        // When (selectedChild == nil は同期的に空集合化)
        viewModel.loadRecordedDaysForDisplayedMonth()

        // Then
        XCTAssertEqual(viewModel.recordedDays, [])
    }

    @MainActor
    func test_loadRecordedDays_filtersBySelectedChildAndMonth() async {
        // Given: childA の 3/5, 3/20 が対象。childB の 3/5・2月・4月 は除外。
        let childA = Child(id: UUID(), name: "A", themeColor: "#FF5733")
        let childB = Child(id: UUID(), name: "B", themeColor: "#33FF57")
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 10)
        let cal = Calendar.current
        func noon(_ y: Int, _ m: Int, _ d: Int) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        }
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon(2026, 3, 5)),   // 対象
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon(2026, 3, 20)),  // 対象
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task.id, recordedAt: noon(2026, 3, 5)),   // 除外(別child)
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon(2026, 2, 28)),  // 除外(前月)
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon(2026, 4, 1)),   // 除外(翌月)
        ]
        viewModel.selectedChild = childA
        viewModel.displayedMonth = RecordViewModel.startOfMonth(noon(2026, 3, 15))

        // When
        viewModel.loadRecordedDaysForDisplayedMonth()
        await waitUntil(timeout: 2.0) { self.viewModel.recordedDays == [5, 20] }

        // Then
        XCTAssertEqual(viewModel.recordedDays, [5, 20])
    }

    // MARK: - #84 月移動と日選択

    @MainActor
    func test_canGoToNextMonth_falseForCurrentMonth_trueForPast() {
        let cal = Calendar.current
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 15))!

        viewModel.displayedMonth = RecordViewModel.startOfMonth(today)
        XCTAssertFalse(viewModel.canGoToNextMonth(today: today))

        viewModel.displayedMonth = cal.date(from: DateComponents(year: 2026, month: 4, day: 1))!
        XCTAssertTrue(viewModel.canGoToNextMonth(today: today))
    }

    @MainActor
    func test_goToPreviousMonth_movesDisplayedMonthBack() {
        let cal = Calendar.current
        viewModel.displayedMonth = cal.date(from: DateComponents(year: 2026, month: 3, day: 1))!

        viewModel.goToPreviousMonth()

        XCTAssertEqual(
            viewModel.displayedMonth,
            cal.date(from: DateComponents(year: 2026, month: 2, day: 1))!
        )
    }

    @MainActor
    func test_goToNextMonth_cappedAtCurrentMonth() {
        let cal = Calendar.current
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 15))!

        // 過去月からは進める
        viewModel.displayedMonth = cal.date(from: DateComponents(year: 2026, month: 4, day: 1))!
        viewModel.goToNextMonth(today: today)
        XCTAssertEqual(viewModel.displayedMonth, cal.date(from: DateComponents(year: 2026, month: 5, day: 1))!)

        // 今日の月で頭打ち (no-op)
        viewModel.displayedMonth = RecordViewModel.startOfMonth(today)
        viewModel.goToNextMonth(today: today)
        XCTAssertEqual(viewModel.displayedMonth, RecordViewModel.startOfMonth(today))
    }

    @MainActor
    func test_monthNavigation_handlesYearBoundary() {
        let cal = Calendar.current
        // goToPreviousMonth: 2026年1月 → 2025年12月 (年跨ぎ)
        viewModel.displayedMonth = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        viewModel.goToPreviousMonth()
        XCTAssertEqual(viewModel.displayedMonth,
                       cal.date(from: DateComponents(year: 2025, month: 12, day: 1))!)

        // canGoToNextMonth: 2025年12月表示・今日=2026年1月 → 進める (年跨ぎ比較)
        let todayJan = cal.date(from: DateComponents(year: 2026, month: 1, day: 10))!
        XCTAssertTrue(viewModel.canGoToNextMonth(today: todayJan))

        // goToNextMonth: 2025年12月 → 2026年1月 (年跨ぎ)
        viewModel.goToNextMonth(today: todayJan)
        XCTAssertEqual(viewModel.displayedMonth,
                       cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!)

        // 今日の月 (2026年1月) で頭打ち
        XCTAssertFalse(viewModel.canGoToNextMonth(today: todayJan))
    }

    @MainActor
    func test_selectDay_setsRecordedDateNoon_ignoresFuture() {
        let cal = Calendar.current
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 15))!
        viewModel.displayedMonth = RecordViewModel.startOfMonth(today)

        // 過去日は選択され noon 正規化される
        viewModel.selectDay(10, today: today)
        let comps = cal.dateComponents([.year, .month, .day, .hour], from: viewModel.recordedDate)
        XCTAssertEqual(comps.year, 2026)
        XCTAssertEqual(comps.month, 6)
        XCTAssertEqual(comps.day, 10)
        XCTAssertEqual(comps.hour, 12)

        // 今日 (15) は選択可能 (guard は strict `>` なので今日は通る)
        viewModel.selectDay(15, today: today)
        XCTAssertEqual(cal.component(.day, from: viewModel.recordedDate), 15)

        // 未来日 (16) は無視され recordedDate は 15 のまま
        viewModel.selectDay(16, today: today)
        XCTAssertEqual(cal.component(.day, from: viewModel.recordedDate), 15)
    }

    @MainActor
    func test_selectChild_triggersRecordedDaysReload() async {
        let cal = Calendar.current
        let base = RecordViewModel.startOfMonth(Date())
        func noon(_ d: Int) -> Date {
            cal.date(byAdding: DateComponents(day: d - 1, hour: 12), to: base)!
        }
        let childA = Child(id: UUID(), name: "A", themeColor: "#FF5733")
        let childB = Child(id: UUID(), name: "B", themeColor: "#33FF57")
        let task = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 10)
        mockHelpTaskRepository.tasks = [task]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: childA.id, helpTaskId: task.id, recordedAt: noon(3)),
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task.id, recordedAt: noon(7)),
            HelpRecord(id: UUID(), childId: childB.id, helpTaskId: task.id, recordedAt: noon(9)),
        ]
        // displayedMonth を records と同じ月アンカーに固定し、月境界 race を排除
        viewModel.displayedMonth = base
        viewModel.selectChild(childA)
        await waitUntil(timeout: 2.0) { self.viewModel.recordedDays == [3] }

        // When: childB に切替 → {7, 9}
        viewModel.selectChild(childB)

        // Then
        await waitUntil(timeout: 2.0) { self.viewModel.recordedDays == [7, 9] }
        XCTAssertEqual(viewModel.recordedDays, [7, 9])
    }

    // MARK: - #150 Feedback Tests

    @MainActor
    private func makeSingleRecordFixture() -> (Child, HelpTask) {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "お風呂を掃除する", isActive: true, coinRate: 10)
        viewModel.availableChildren = [child]
        viewModel.availableTasks = [task]
        // selectChild / selectTask を通すと選択触覚が加算されるため直接代入する
        viewModel.selectedChild = child
        viewModel.selectedTask = task
        return (child, task)
    }

    @MainActor
    func test_recordHelp_playsSoundAndHaptic() async {
        _ = makeSingleRecordFixture()

        viewModel.recordHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        XCTAssertTrue(mockSoundService.playCoinEarnSoundCalled)
        XCTAssertTrue(mockSoundService.playTaskCompleteSoundCalled)
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 1)
    }

    @MainActor
    func test_recordHelp_hapticDisabled_playsSoundOnly() async {
        fakeFeedbackSettings.isHapticEnabled = false
        _ = makeSingleRecordFixture()

        viewModel.recordHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // fixture が壊れて guard で早期 return すると isLoading が false のままとなり
        // 「何も起きていないのに green」になる。記録が成立したことを先に固定する。
        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        XCTAssertTrue(mockSoundService.playCoinEarnSoundCalled, "サウンドは ON のままなので鳴るべき")
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 0, "ハプティクス OFF なのに触覚が鳴っている")
    }

    @MainActor
    func test_recordHelp_soundDisabled_playsHapticOnly() async {
        fakeFeedbackSettings.isSoundEnabled = false
        _ = makeSingleRecordFixture()

        viewModel.recordHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // 「鳴らないこと」だけを見るテストは、記録自体が起きていなくても green になる。
        // 記録の成立を先に固定してから不在を assert する。
        XCTAssertEqual(mockHelpRecordRepository.records.count, 1)
        XCTAssertFalse(mockSoundService.playCoinEarnSoundCalled, "サウンド OFF なのに効果音が鳴っている")
        XCTAssertFalse(mockSoundService.playTaskCompleteSoundCalled)
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 1, "触覚は ON のままなので鳴るべき")
    }

    @MainActor
    func test_recordHelp_saveFailed_playsErrorHaptic() async {
        let (_, task) = makeSingleRecordFixture()
        mockHelpRecordRepository.failingHelpTaskIds = [task.id]

        viewModel.recordHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        // 保存が実際に失敗したことを先に固定する (guard 早期 return 等で
        // 何も起きていないのに green になるのを防ぐ)
        XCTAssertTrue(mockHelpRecordRepository.records.isEmpty, "保存が失敗したので記録は残らないはず")
        XCTAssertEqual(mockHaptic.errorOccurredCallCount, 1)
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 0)
        XCTAssertNotNil(viewModel.errorMessage, "保存失敗時はエラーメッセージが表示されるべき")
    }

    @MainActor
    func test_recordBulkHelp_partialFailure_playsSuccessHapticOnly() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        let t2 = HelpTask(id: UUID(), name: "B", isActive: true, coinRate: 20)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1, t2]
        // 一部成功の後の読み直しで選択が外れないよう、リポジトリにも同じお手伝いを置く (#364)
        mockHelpTaskRepository.tasks = [t1, t2]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id, t2.id]
        mockHelpRecordRepository.failingHelpTaskIds = [t2.id]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(viewModel.selectedTaskIds, [t2.id], "部分失敗が実際に起きたことを固定する (失敗注入が壊れたら全件成功に退化して静かに通ってしまう)")
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 1, "成功分があるので成功触覚は鳴るべき")
        XCTAssertEqual(mockHaptic.errorOccurredCallCount, 0, "部分失敗でエラー触覚まで鳴らすと二重振動になる")
    }

    @MainActor
    func test_recordBulkHelp_allFailed_playsErrorHaptic() async {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id]
        mockHelpRecordRepository.failingHelpTaskIds = [t1.id]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(mockHaptic.errorOccurredCallCount, 1)
        XCTAssertEqual(mockHaptic.helpRecordedCallCount, 0)
        XCTAssertFalse(mockSoundService.playCoinEarnSoundCalled, "1 件も成功していないので成功音は鳴らない")
    }

    @MainActor
    func test_recordBulkHelp_allFailed_hapticDisabled_playsNothing() async {
        fakeFeedbackSettings.isHapticEnabled = false
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let t1 = HelpTask(id: UUID(), name: "A", isActive: true, coinRate: 10)
        viewModel.availableChildren = [child]
        viewModel.selectedChild = child
        viewModel.availableTasks = [t1]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [t1.id]
        mockHelpRecordRepository.failingHelpTaskIds = [t1.id]

        viewModel.recordBulkHelp()
        await waitUntil(timeout: 2.0) { !self.viewModel.isLoading }

        XCTAssertEqual(mockHaptic.errorOccurredCallCount, 0)
        XCTAssertNotNil(viewModel.errorMessage, "触覚 OFF でもエラーメッセージ表示は従来どおり")
    }

    // MARK: - #150 Selection Haptics

    @MainActor
    func test_selectTask_firesTaskSelectionHaptic() {
        let task = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 10)

        viewModel.selectTask(task)

        XCTAssertEqual(viewModel.selectedTask?.id, task.id)
        XCTAssertEqual(mockHaptic.taskSelectionCallCount, 1)
    }

    @MainActor
    func test_selectChild_firesChildSelectionHaptic() {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")

        viewModel.selectChild(child)

        XCTAssertEqual(viewModel.selectedChild?.id, child.id)
        XCTAssertEqual(mockHaptic.childSelectionCallCount, 1)
    }

    @MainActor
    func test_toggleTaskSelection_addsThenRemoves() {
        let task = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 10)
        viewModel.isBulkMode = true

        viewModel.toggleTaskSelection(task)
        XCTAssertEqual(viewModel.selectedTaskIds, [task.id])

        viewModel.toggleTaskSelection(task)
        XCTAssertTrue(viewModel.selectedTaskIds.isEmpty)
    }

    @MainActor
    func test_toggleTaskSelection_firesHapticOnBothDirections() {
        let task = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 10)
        viewModel.isBulkMode = true

        viewModel.toggleTaskSelection(task)
        viewModel.toggleTaskSelection(task)

        XCTAssertEqual(mockHaptic.taskSelectionCallCount, 2, "選択・解除のどちらでも手応えを返すべき")
    }

    @MainActor
    func test_selection_hapticDisabled_firesNothing() {
        fakeFeedbackSettings.isHapticEnabled = false
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let task = HelpTask(id: UUID(), name: "ゴミ出し", isActive: true, coinRate: 10)

        viewModel.selectChild(child)
        viewModel.selectTask(task)
        viewModel.toggleTaskSelection(task)

        XCTAssertEqual(mockHaptic.childSelectionCallCount, 0)
        XCTAssertEqual(mockHaptic.taskSelectionCallCount, 0)
        XCTAssertEqual(viewModel.selectedTaskIds, [task.id], "触覚 OFF でも選択自体は機能するべき")
    }

    // MARK: - #354 日をまたいで前面に戻ったときの記録日

    /// テストの中で時計を進めるための箱 (ViewModel の `now` から読む)
    private final class TestClock {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @MainActor
    private func makeViewModel(clock: TestClock) -> RecordViewModel {
        RecordViewModel(
            childRepository: mockChildRepository,
            helpTaskRepository: mockHelpTaskRepository,
            helpRecordRepository: mockHelpRecordRepository,
            soundService: mockSoundService,
            hapticFeedback: mockHaptic,
            feedbackSettings: fakeFeedbackSettings,
            now: { clock.now }
        )
    }

    @MainActor
    func test_syncToToday_untouchedDate_rollsToNewDay_acrossYearAndAgain() {
        // 12/31 21:00 に作った (= 日を選んでいない) ViewModel を、元日の 7:30 に前面へ戻す
        let clock = TestClock(date(2026, 12, 31, 21))
        let vm = makeViewModel(clock: clock)

        clock.now = date(2027, 1, 1, 7, 30)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2027, 1, 1, 12), "記録日は今日 (1/1) の 12:00 になる")
        XCTAssertEqual(vm.displayedMonth, date(2027, 1, 1), "カレンダーも今日の月 (年をまたいで 2027年1月) に移る")

        // 2 周目: 次の日にもう一度前面に戻すと、また今日に合わせる
        clock.now = date(2027, 1, 2, 6)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2027, 1, 2, 12))
        XCTAssertEqual(vm.displayedMonth, date(2027, 1, 1))
    }

    @MainActor
    func test_syncToToday_todaySelectedExplicitly_rollsToNewDay() {
        // 11/30 にカレンダーで「今日 (30)」を押してから、翌朝に前面へ戻す
        let clock = TestClock(date(2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)
        vm.selectDay(30, today: clock.now)
        XCTAssertEqual(vm.recordedDate, date(2026, 11, 30, 12))

        clock.now = date(2026, 12, 1, 7, 30)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 12, 1, 12), "前の今日を選んでいたなら今日に合わせる")
        XCTAssertEqual(vm.displayedMonth, date(2026, 12, 1))
    }

    @MainActor
    func test_syncToToday_pastDaySelected_keepsSelection_evenNextDayAgain() {
        // 11/30 に、親が意図して昨日 (29) を選んだ
        let clock = TestClock(date(2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)
        vm.selectDay(29, today: clock.now)

        clock.now = date(2026, 12, 1, 7, 30)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 11, 29, 12), "親が選んだ過去の日はそのまま残す")
        XCTAssertEqual(vm.displayedMonth, date(2026, 11, 1), "カレンダーの月も動かさない")

        // 2 周目: さらに次の日に戻しても、選んだ日は残る
        clock.now = date(2026, 12, 2, 7)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 11, 29, 12))
    }

    @MainActor
    func test_syncToToday_sameDay_keepsSelection() {
        // 同じ日のうちに前面へ戻しただけなら何も変えない (選んだ昨日も残る)
        let clock = TestClock(date(2026, 11, 30, 8))
        let vm = makeViewModel(clock: clock)
        vm.selectDay(29, today: clock.now)

        clock.now = date(2026, 11, 30, 23, 59)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 11, 29, 12))
        XCTAssertEqual(vm.displayedMonth, date(2026, 11, 1))
    }

    @MainActor
    func test_syncToToday_reloadsCountsAndRecordedDaysForNewDay() async {
        // 合わせ直した日の件数 (#73) とカレンダーの記録ドットを読み直す
        let clock = TestClock(date(2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let taskId = UUID()
        vm.selectedChild = child
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: taskId, recordedAt: date(2026, 12, 1, 12))
        ]

        clock.now = date(2026, 12, 1, 7, 30)
        vm.syncToTodayIfDayChanged()

        await waitUntil { vm.existingRecordCount(for: taskId) == 1 && vm.recordedDays == [1] }
        XCTAssertEqual(vm.existingRecordCount(for: taskId), 1)
        XCTAssertEqual(vm.recordedDays, [1])
    }

    @MainActor
    func test_syncToToday_pickTodayAfterKeepingPastDay_rollsNextDay() {
        // 11/30 に昨日を選ぶ → 12/1 は残る → 12/1 に今日を押す → 12/2 には今日へ動く (3 周目)
        let clock = TestClock(date(2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)
        vm.selectDay(29, today: clock.now)

        clock.now = date(2026, 12, 1, 7)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 11, 29, 12))

        vm.goToNextMonth(today: clock.now)
        vm.selectDay(1, today: clock.now)
        XCTAssertEqual(vm.recordedDate, date(2026, 12, 1, 12))

        clock.now = date(2026, 12, 2, 7)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 12, 2, 12), "日が変わらなかった回も「最後に見た今日」は進めておく")
    }

    @MainActor
    func test_syncToToday_clockMovedBack_movesToEarlierToday() {
        // 時計を戻された (12/5 → 12/1) ときも、記録日が未来に残らないよう今日に合わせる
        let clock = TestClock(date(2026, 12, 5, 9))
        let vm = makeViewModel(clock: clock)

        clock.now = date(2026, 12, 1, 9)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 12, 1, 12))
    }

    @MainActor
    func test_syncToToday_parentBrowsingAnotherMonth_keepsCalendarMonth() {
        // 日は選ばずにカレンダーで 10 月を見ていた → 翌日、記録日は今日になるがカレンダーの月は動かさない
        let clock = TestClock(date(2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)
        vm.goToPreviousMonth()
        XCTAssertEqual(vm.displayedMonth, date(2026, 10, 1))

        clock.now = date(2026, 12, 1, 7)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, date(2026, 12, 1, 12))
        XCTAssertEqual(vm.displayedMonth, date(2026, 10, 1))
    }

    @MainActor
    func test_syncToToday_timeZoneChanged_stillRollsToNewDay() {
        // 日本 (JST) で作り、米国西海岸 (PST) へ移って翌朝に開く。日は選んでいない
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }
        func zoned(_ id: String, _ y: Int, _ m: Int, _ d: Int, _ h: Int) -> Date {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: id)!
            return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }

        NSTimeZone.default = TimeZone(identifier: "Asia/Tokyo")!
        let clock = TestClock(zoned("Asia/Tokyo", 2026, 11, 30, 21))
        let vm = makeViewModel(clock: clock)

        NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
        clock.now = zoned("America/Los_Angeles", 2026, 12, 1, 7)
        vm.syncToTodayIfDayChanged()
        XCTAssertEqual(vm.recordedDate, zoned("America/Los_Angeles", 2026, 12, 1, 12))
    }

    // MARK: - 記録した時の単価 (#310)

    @MainActor
    func testRecordHelpSavesRateAtRecordingTime() async {
        viewModel.selectChild(Child(id: UUID(), name: "太郎", themeColor: "#FF5733"))
        viewModel.selectTask(HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true, coinRate: 25))

        viewModel.recordHelp()
        await waitUntil { !self.viewModel.isLoading }

        XCTAssertEqual(mockHelpRecordRepository.records.map(\.coinRate), [25])
    }

    @MainActor
    func test_recordBulkHelp_savesEachTaskRate() async {
        let dishes = HelpTask(id: UUID(), name: "お皿洗い", isActive: true, coinRate: 15)
        let bath = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true, coinRate: 25)
        viewModel.selectChild(Child(id: UUID(), name: "太郎", themeColor: "#FF5733"))
        viewModel.availableTasks = [dishes, bath]
        viewModel.isBulkMode = true
        viewModel.selectedTaskIds = [dishes.id, bath.id]

        viewModel.recordBulkHelp()
        await waitUntil { !self.viewModel.isLoading }

        let rates = Dictionary(uniqueKeysWithValues: mockHelpRecordRepository.records.map { ($0.helpTaskId, $0.coinRate) })
        XCTAssertEqual(rates[dishes.id], .some(15))
        XCTAssertEqual(rates[bath.id], .some(25))
    }
}
