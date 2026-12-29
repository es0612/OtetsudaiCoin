import Foundation

@MainActor
@Observable
class HelpRecordEditViewModel: BaseViewModel {
    var selectedTask: HelpTask?
    var recordedDate: Date = Date()
    var availableTasks: [HelpTask] = []
    
    private let helpRecord: HelpRecord
    private let child: Child
    private let helpRecordRepository: HelpRecordRepository
    private let helpTaskRepository: HelpTaskRepository
    /// 「今」を返す。テストで固定できるように注入する (#346)
    private let now: () -> Date
    
    init(
        helpRecord: HelpRecord,
        child: Child,
        helpRecordRepository: HelpRecordRepository,
        helpTaskRepository: HelpTaskRepository,
        now: @escaping () -> Date = { Date() }
    ) {
        self.helpRecord = helpRecord
        self.child = child
        self.helpRecordRepository = helpRecordRepository
        self.helpTaskRepository = helpTaskRepository
        self.now = now
        self.recordedDate = helpRecord.recordedAt
        super.init()
        
        DebugLogger.logViewModelState(
            viewModel: "HelpRecordEditViewModel",
            state: "Initialized",
            details: "HelpRecord ID: \(helpRecord.id), Child: \(child.name)"
        )
    }
    
    deinit {
        DebugLogger.logViewModelState(
            viewModel: "HelpRecordEditViewModel",
            state: "Deinitializing",
            details: "Cancelling any running tasks"
        )
        cancelLoadDataTask()
    }
    
    func loadData() {
        DebugLogger.logViewModelState(
            viewModel: "HelpRecordEditViewModel",
            state: "loadData Started",
            details: "Setting loading to true"
        )
        setLoading(true)
        
        // 既存のタスクをキャンセル
        cancelLoadDataTask()
        
        loadDataTask = Task {
            let startTime = Date()
            DebugLogger.logTaskStart(taskName: "HelpRecordEditViewModel.loadData")
            
            do {
                DebugLogger.debug("Calling helpTaskRepository.findActive()")
                var tasks = try await helpTaskRepository.findActive()
                
                // #353: 記録のお手伝いが無効でも、そのお手伝いだけは一覧の先頭に足して選べる状態にする。
                // 足さないと、日付だけ直したつもりでも別のお手伝い (とコイン) に書き換わる
                if !tasks.contains(where: { $0.id == helpRecord.helpTaskId }),
                   let recordTask = try await helpTaskRepository.findById(helpRecord.helpTaskId) {
                    tasks.insert(recordTask, at: 0)
                }
                
                // Taskがキャンセルされているかチェック
                try Task.checkCancellation()
                
                await MainActor.run {
                    DebugLogger.logViewModelState(
                        viewModel: "HelpRecordEditViewModel",
                        state: "Tasks Loaded",
                        details: "Found \(tasks.count) tasks (active + the record's own task)"
                    )
                    
                    availableTasks = tasks
                    
                    // 現在のタスクを選択状態にする
                    selectedTask = tasks.first { $0.id == helpRecord.helpTaskId }
                    
                    // タスクが見つからない場合のログ出力。
                    // 別のお手伝いを勝手に選ぶと記録が書き換わるので、選ばずに親に選んでもらう (#353)
                    if selectedTask == nil && !tasks.isEmpty {
                        DebugLogger.warning("既存のタスクID \(helpRecord.helpTaskId) が見つかりません。お手伝いは選ばずにおきます")
                    } else if selectedTask != nil {
                        DebugLogger.info("既存タスクを選択: \(selectedTask!.name)")
                    } else {
                        DebugLogger.warning("利用可能なタスクがありません")
                    }
                    
                    DebugLogger.logViewModelState(
                        viewModel: "HelpRecordEditViewModel",
                        state: "Loading Completed",
                        details: "Setting loading to false"
                    )
                    setLoading(false)
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.loadData",
                        duration: Date().timeIntervalSince(startTime),
                        success: true
                    )
                }
            } catch {
                // Taskがキャンセルされた場合は処理しない
                if error is CancellationError {
                    DebugLogger.info("loadData task was cancelled")
                    return
                }
                
                await MainActor.run {
                    DebugLogger.logViewModelState(
                        viewModel: "HelpRecordEditViewModel",
                        state: "Loading Failed",
                        details: "Error: \(error.localizedDescription)"
                    )
                    setUserFriendlyError(error)
                    setLoading(false)
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.loadData",
                        duration: Date().timeIntervalSince(startTime),
                        success: false,
                        error: error
                    )
                }
            }
        }
    }
    
    func saveChanges() {
        DebugLogger.logViewModelState(
            viewModel: "HelpRecordEditViewModel",
            state: "saveChanges Started"
        )
        
        guard let task = selectedTask else {
            DebugLogger.warning("saveChanges failed: No task selected")
            setError(String(localized: "お手伝いタスクを選択してください"))
            return
        }
        
        // #346: 未来の日は保存しない。時刻ではなく日で比べる (今日のうちなら今より後でもよい)
        let calendar = Calendar.current
        if calendar.startOfDay(for: recordedDate) > calendar.startOfDay(for: now()) {
            DebugLogger.warning("saveChanges failed: future date \(recordedDate)")
            setError(String(localized: "未来の日付には変更できません"))
            return
        }
        // 記録画面と同じく 12:00 にそろえる (履歴・並べ替えは日単位で絞る。#333・#339)
        let normalizedDate = RecordViewModel.normalizeToNoon(recordedDate)
        
        DebugLogger.info("saveChanges: Selected task - \(task.name) (ID: \(task.id))")
        setLoading(true)
        
        Task {
            let startTime = Date()
            DebugLogger.logTaskStart(taskName: "HelpRecordEditViewModel.saveChanges")
            
            do {
                // 日付だけの修正では、記録した時の単価を変えない。お手伝いを選び直したら、
                // 選んだお手伝いの今の単価にする (#310)
                let coinRate = task.id == helpRecord.helpTaskId ? helpRecord.coinRate : task.coinRate
                let updatedRecord = HelpRecord(
                    id: helpRecord.id,
                    childId: helpRecord.childId,
                    helpTaskId: task.id,
                    recordedAt: normalizedDate,
                    coinRate: coinRate
                )
                
                DebugLogger.debug("Updating record: \(updatedRecord.id)")
                try await helpRecordRepository.update(updatedRecord)
                
                await MainActor.run {
                    DebugLogger.info("Record updated successfully")
                    // データ更新の通知
                    NotificationManager.shared.notifyHelpRecordUpdated()
                    setSuccess(String(localized: "記録を更新しました"))
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.saveChanges",
                        duration: Date().timeIntervalSince(startTime),
                        success: true
                    )
                }
            } catch {
                await MainActor.run {
                    DebugLogger.error("saveChanges failed: \(error.localizedDescription)")
                    setUserFriendlyError(error)
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.saveChanges",
                        duration: Date().timeIntervalSince(startTime),
                        success: false,
                        error: error
                    )
                }
            }
        }
    }
    
    func deleteRecord() {
        DebugLogger.logViewModelState(
            viewModel: "HelpRecordEditViewModel",
            state: "deleteRecord Started",
            details: "Record ID: \(helpRecord.id)"
        )
        setLoading(true)
        
        Task {
            let startTime = Date()
            DebugLogger.logTaskStart(taskName: "HelpRecordEditViewModel.deleteRecord")
            
            do {
                DebugLogger.debug("Deleting record: \(helpRecord.id)")
                try await helpRecordRepository.delete(helpRecord.id)
                
                await MainActor.run {
                    DebugLogger.info("Record deleted successfully")
                    // データ更新の通知
                    NotificationManager.shared.notifyHelpRecordUpdated()
                    setSuccess(String(localized: "記録を削除しました"))
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.deleteRecord",
                        duration: Date().timeIntervalSince(startTime),
                        success: true
                    )
                }
            } catch {
                await MainActor.run {
                    DebugLogger.error("deleteRecord failed: \(error.localizedDescription)")
                    setUserFriendlyError(error)
                    
                    DebugLogger.logTaskEnd(
                        taskName: "HelpRecordEditViewModel.deleteRecord",
                        duration: Date().timeIntervalSince(startTime),
                        success: false,
                        error: error
                    )
                }
            }
        }
    }
    
    /// 日付ピッカーで選べる最後の日時 (今日の終わり)。未来の日は選べない (#346)。
    /// 今の時刻を上限にすると、午前中に今日 12:00 の記録を開いたとき値が上限を超え、
    /// ピッカーが引き下げて「変更あり」になりうるので、日の終わりにする
    var latestSelectableDate: Date {
        let calendar = Calendar.current
        let startOfTomorrow = calendar.dateInterval(of: .day, for: now())?.end ?? now()
        return startOfTomorrow.addingTimeInterval(-1)
    }

    var hasChanges: Bool {
        guard let task = selectedTask else { 
            DebugLogger.debug("hasChanges: false (no task selected)")
            return false 
        }
        
        let taskChanged = task.id != helpRecord.helpTaskId
        let timeInterval = abs(recordedDate.timeIntervalSince(helpRecord.recordedAt))
        let dateChanged = timeInterval > 60 // 1分以上の差があれば変更とみなす
        let result = taskChanged || dateChanged
        
        DebugLogger.debug("hasChanges: \(result) (task: \(taskChanged), date: \(dateChanged), interval: \(timeInterval)s)")
        return result
    }
}