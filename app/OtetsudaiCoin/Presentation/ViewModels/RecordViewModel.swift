import Foundation

@MainActor
@Observable
class RecordViewModel: BaseViewModel {
    var availableChildren: [Child] = []
    var availableTasks: [HelpTask] = []
    var selectedChild: Child?
    var selectedTask: HelpTask?
    var lastRecordedCoinValue: Int = 10
    var recordedDate: Date = Date()
    var hasRecordedInSession: Bool = false
    var isBulkMode: Bool = false
    var selectedTaskIds: Set<UUID> = []
    var warningMessage: String? = nil
    var existingRecordCounts: [UUID: Int] = [:]
    var displayedMonth: Date = RecordViewModel.startOfMonth(Date())
    var recordedDays: Set<Int> = []

    func existingRecordCount(for taskId: UUID) -> Int {
        return existingRecordCounts[taskId] ?? 0
    }

    func resetSessionState() {
        hasRecordedInSession = false
        selectedTask = nil
        clearMessages()
    }

    func toggleBulkMode() {
        isBulkMode.toggle()
        selectedTask = nil
        selectedTaskIds = []
        clearErrorMessage()
    }
    
    private let childRepository: ChildRepository
    private let helpTaskRepository: HelpTaskRepository
    private let helpRecordRepository: HelpRecordRepository
    private let soundService: SoundServiceProtocol
    private let hapticFeedback: HapticFeedbackProviding
    private let feedbackSettings: FeedbackSettingsServiceProtocol
    private var loadChildrenTask: Task<Void, Never>?
    private var loadCountsTask: Task<Void, Never>?
    private var loadRecordedDaysTask: Task<Void, Never>?
    private let now: () -> Date
    /// 最後に見た「今日」の年月日。日をまたいだかの判定に使う (#354)。
    /// 時刻 (その日の 0:00) で持つと、タイムゾーンが変わったときに一致しなくなるので年月日で持つ
    private var lastSeenDay: DateComponents

    init(
        childRepository: ChildRepository,
        helpTaskRepository: HelpTaskRepository,
        helpRecordRepository: HelpRecordRepository,
        soundService: SoundServiceProtocol? = nil,
        hapticFeedback: HapticFeedbackProviding? = nil,
        feedbackSettings: FeedbackSettingsServiceProtocol? = nil,
        now: @escaping () -> Date = { Date() }
    ) {
        self.childRepository = childRepository
        self.helpTaskRepository = helpTaskRepository
        self.helpRecordRepository = helpRecordRepository
        self.soundService = soundService ?? SoundService()
        self.hapticFeedback = hapticFeedback ?? SystemHapticFeedbackProvider()
        self.feedbackSettings = feedbackSettings ?? FeedbackSettingsService()
        self.now = now
        let current = now()
        self.lastSeenDay = RecordViewModel.dayComponents(current)
        super.init()
        self.recordedDate = current
        self.displayedMonth = RecordViewModel.startOfMonth(current)
    }

    /// 触覚は設定で OFF にできる。発火箇所が増えてもガードの入れ忘れが起きないよう
    /// 判定をここへ集約する (#150)。
    private func fireHaptic(_ fire: () -> Void) {
        guard feedbackSettings.isHapticEnabled else { return }
        fire()
    }

    /// 記録が 1 件以上成功したときの演出 (#150)。
    /// 効果音とハプティクスはそれぞれ設定で個別に OFF にできる。
    /// recordHelp / recordBulkHelp の両方から呼ぶため、従来 2 箇所に重複していた
    /// 効果音ブロックもここへ集約する。
    private func playSuccessFeedback() {
        if feedbackSettings.isSoundEnabled {
            do {
                try soundService.playCoinEarnSound()
                try soundService.playTaskCompleteSound()
            } catch {
                // 効果音の再生に失敗した場合はエラー音にフォールバックする (従来挙動)
                try? soundService.playErrorSound()
            }
        }
        fireHaptic { hapticFeedback.helpRecorded() }
    }

    /// 記録が 1 件も成功しなかったときの演出 (#150)。
    /// 効果音は従来どおり鳴らさず、触覚だけを足す。
    private func playErrorFeedback() {
        fireHaptic { hapticFeedback.errorOccurred() }
    }

    override func setupNotificationListeners() {
        // NotificationManagerを使用して通知を監視
        NotificationManager.shared.observeChildrenUpdates(
            action: { [weak self] in
                Task { @MainActor in
                    self?.loadChildren()
                }
            },
            cancellables: &cancellables
        )
        
        NotificationManager.shared.observeHelpRecordUpdates(
            action: { [weak self] in 
                Task { @MainActor in
                    self?.loadData()
                }
            },
            cancellables: &cancellables
        )
    }
    
    /// id だけでなく、画面に出す項目まで同じかを比べる (#366)
    nonisolated static func hasSameContents(_ lhs: [HelpTask], _ rhs: [HelpTask]) -> Bool {
        guard lhs.count == rhs.count else { return false }
        return zip(lhs, rhs).allSatisfy { left, right in
            left.id == right.id && left.name == right.name && left.isActive == right.isActive
                && left.coinRate == right.coinRate && left.sortOrder == right.sortOrder && left.icon == right.icon
        }
    }

    @MainActor
    func loadData() {
        // 実行中のタスクをキャンセル
        cancelLoadDataTask()
        
        setLoading(true)
        
        loadDataTask = Task {
            do {
                let children = try await childRepository.findAll()
                let tasks = try await helpTaskRepository.findActive()
                
                // タスクがキャンセルされていないか確認
                guard !Task.isCancelled else { return }
                
                availableChildren = children
                // HelpTask の == は id だけを比べ、@Observable は「等しい値」の代入を通知しない (#366)。
                // 設定で単価・名前・アイコンだけを変えたときも一覧 (カードの単価・一括の合計) に伝わるよう、
                // id が同じで中身が違うときは、いったん空にしてから入れ直す
                if availableTasks == tasks && !Self.hasSameContents(availableTasks, tasks) {
                    availableTasks = []
                }
                availableTasks = tasks
                
                // 選択された子供が利用可能な子供リストに含まれているかチェック
                if let selectedChild = selectedChild {
                    if !children.contains(where: { $0.id == selectedChild.id }) {
                        // 選択された子供が削除されていた場合、選択をクリア
                        self.selectedChild = nil
                    }
                }
                
                // まだ子供が選択されていない場合、最初の子供を自動選択
                if selectedChild == nil && !children.isEmpty {
                    selectedChild = children.first
                }

                // 選んだお手伝いも一覧に合わせ直す (#364)。ViewModel は使い回される (#152) ので、
                // 設定で消した・無効にしたお手伝いが選ばれたまま残ると、そのまま記録できてしまう。
                // 残っていれば新しい値 (名前・単価) に差し替え、選んだままにする
                // HelpTask の == は id だけを比べ、@Observable は「等しい値」の代入を通知しない。
                // 名前・単価の変更を下のバーに伝えるため、いったん nil にしてから入れ直す
                if let selectedTask = selectedTask {
                    self.selectedTask = nil
                    self.selectedTask = tasks.first { $0.id == selectedTask.id }
                }
                selectedTaskIds.formIntersection(tasks.map(\.id))

                setLoading(false)
                loadExistingCountsForCurrentDateAndChild()
                loadRecordedDaysForDisplayedMonth()   // ← 追加
            } catch {
                guard !Task.isCancelled else { return }
                setUserFriendlyError(error)
                setLoading(false)
            }
        }
    }
    
    @MainActor
    func loadTasks() {
        loadData()
    }
    
    func loadChildren() {
        // 実行中のタスクをキャンセル
        loadChildrenTask?.cancel()
        
        // 子供データのみ更新
        loadChildrenTask = Task {
            do {
                let children = try await childRepository.findAll()
                
                // タスクがキャンセルされていないか確認
                guard !Task.isCancelled else { return }
                
                availableChildren = children
                
                // 選択された子供が削除されていた場合、選択をクリア
                if let selectedChild = selectedChild,
                   !children.contains(where: { $0.id == selectedChild.id }) {
                    self.selectedChild = nil
                }
                
                // まだ子供が選択されていない場合、最初の子供を自動選択
                if selectedChild == nil && !children.isEmpty {
                    selectedChild = children.first
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    setUserFriendlyError(error)
                }
            }
        }
    }
    
    func selectChild(_ child: Child) {
        let isChangingChild = selectedChild != nil && selectedChild?.id != child.id
        selectedChild = child
        if isChangingChild {
            selectedTaskIds = []
            selectedTask = nil
        }
        // 成功メッセージは保持し、エラーメッセージのみクリア
        clearErrorMessage()
        loadExistingCountsForCurrentDateAndChild()
        loadRecordedDaysForDisplayedMonth()   // ← 追加
        fireHaptic { hapticFeedback.childSelection() }
    }

    func setPreselectedChild(_ child: Child) {
        selectedChild = child
    }

    func selectTask(_ task: HelpTask) {
        selectedTask = task
        // 成功メッセージは保持し、エラーメッセージのみクリア
        clearErrorMessage()
        fireHaptic { hapticFeedback.taskSelection() }
    }

    /// 一括モードでのタスク選択トグル (#150)。
    ///
    /// 従来は RecordView の onTap closure が selectedTaskIds を直接書き換えていたため、
    /// テストが書けず触覚も挟めなかった。判定を ViewModel 側へ寄せて両方を解決する。
    func toggleTaskSelection(_ task: HelpTask) {
        if selectedTaskIds.contains(task.id) {
            selectedTaskIds.remove(task.id)
        } else {
            selectedTaskIds.insert(task.id)
        }
        fireHaptic { hapticFeedback.taskSelection() }
    }

    @MainActor
    func recordBulkHelp() {
        clearErrorMessage()
        warningMessage = nil

        guard let child = selectedChild else {
            setError(String(localized: "お子様を選択してください"))
            return
        }
        guard !selectedTaskIds.isEmpty else {
            return
        }

        let targetIds = selectedTaskIds
        let tasksById = Dictionary(uniqueKeysWithValues: availableTasks.map { ($0.id, $0) })

        setLoading(true)

        Task {
            var successIds: Set<UUID> = []
            var failureIds: Set<UUID> = []       // もう一度押せば記録できるかもしれない失敗
            var unavailableIds: Set<UUID> = []   // 消した・無効にしたお手伝い。押し直しても記録できない (#366)
            var isChildMissing = false
            var totalCoins = 0
            let normalizedDate = Self.normalizeToNoon(recordedDate)

            for taskId in targetIds {
                guard let task = tasksById[taskId] else {
                    unavailableIds.insert(taskId)
                    continue
                }
                let helpRecord = HelpRecord(
                    id: UUID(),
                    childId: child.id,
                    helpTaskId: taskId,
                    recordedAt: normalizedDate,
                    coinRate: task.coinRate
                )
                do {
                    try await helpRecordRepository.save(helpRecord)
                    successIds.insert(taskId)
                    totalCoins += task.coinRate
                } catch HelpRecordRepositoryError.helpTaskNotFound {
                    unavailableIds.insert(taskId)
                } catch HelpRecordRepositoryError.childNotFound {
                    isChildMissing = true
                    failureIds.insert(taskId)
                } catch {
                    failureIds.insert(taskId)
                }
            }

            // 演出 (成功 1 件以上で発火。部分失敗でも成功側のみ鳴らす)
            if !successIds.isEmpty {
                playSuccessFeedback()
            }

            lastRecordedCoinValue = totalCoins
            selectedTaskIds = failureIds

            // 通知は実際に save できた件があるときだけ送る (全件失敗時に loadData → setLoading(true) で errorMessage が消えてしまうのを防ぐ)
            if !successIds.isEmpty {
                NotificationManager.shared.notifyHelpRecordUpdated()
            }

            if !successIds.isEmpty {
                hasRecordedInSession = true
                let successCount = successIds.count
                // 文字列補間で xcstrings の plural variations を利用 (String(format:) は variations を bypass)
                setSuccess(String(localized: "\(successCount) 件記録しました！"))
            }
            if !successIds.isEmpty {
                var warnings: [String] = []
                if !failureIds.isEmpty {
                    let failureCount = failureIds.count
                    warnings.append(String(localized: "\(failureCount) 件失敗、もう一度タップしてください"))
                }
                if !unavailableIds.isEmpty {
                    let unavailableCount = unavailableIds.count
                    warnings.append(String(localized: "\(unavailableCount) 件は今は使えないお手伝いのため、記録できませんでした"))
                }
                if !warnings.isEmpty {
                    warningMessage = warnings.joined(separator: "\n")
                }
            } else {
                playErrorFeedback()
                // 選び直せば直る失敗は、1 件モード (recordHelp) と同じ文言で伝える (#366)
                if isChildMissing {
                    setUserFriendlyError(HelpRecordRepositoryError.childNotFound)
                } else if failureIds.isEmpty {
                    setUserFriendlyError(HelpRecordRepositoryError.helpTaskNotFound)
                } else {
                    setError(String(localized: "記録に失敗しました"))
                }
            }
            setLoading(false)
        }
    }

    @MainActor
    func recordHelp() {
        clearErrorMessage()
        
        guard let child = selectedChild else {
            setError(String(localized: "お子様を選択してください"))
            return
        }

        guard let task = selectedTask else {
            setError(String(localized: "お手伝いタスクを選択してください"))
            return
        }
        
        setLoading(true)
        
        Task {
            do {
                let normalizedDate = Self.normalizeToNoon(recordedDate)
                let helpRecord = HelpRecord(
                    id: UUID(),
                    childId: child.id,
                    helpTaskId: task.id,
                    recordedAt: normalizedDate,
                    coinRate: task.coinRate
                )
                
                try await helpRecordRepository.save(helpRecord)

                // 演出 (効果音 + 触覚)
                playSuccessFeedback()

                // アニメーション用にコイン値を保存
                lastRecordedCoinValue = task.coinRate

                // データ更新の通知
                NotificationManager.shared.notifyHelpRecordUpdated()

                hasRecordedInSession = true
                setSuccess(String(localized: "お手伝いを記録しました！"))
                selectedTask = nil
            } catch {
                playErrorFeedback()
                setUserFriendlyError(error)
            }
        }
    }

    @MainActor
    func loadExistingCountsForCurrentDateAndChild() {
        loadCountsTask?.cancel()

        guard let child = selectedChild else {
            existingRecordCounts = [:]
            return
        }

        let targetDate = recordedDate
        let cal = Calendar.current
        let startOfDay = cal.startOfDay(for: targetDate)
        guard let endOfDay = cal.date(byAdding: .day, value: 1, to: startOfDay)?.addingTimeInterval(-1) else {
            return
        }

        loadCountsTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let records = try await self.helpRecordRepository.findByDateRange(from: startOfDay, to: endOfDay)
                guard !Task.isCancelled else { return }
                let filtered = records.filter { $0.childId == child.id }
                let map = Dictionary(grouping: filtered, by: { $0.helpTaskId }).mapValues { $0.count }
                await MainActor.run {
                    self.existingRecordCounts = map
                }
            } catch {
                // count 取得失敗時は無視 (UX 影響低、既存 errorMessage を上書きしない)
            }
        }
    }

    @MainActor
    func loadRecordedDaysForDisplayedMonth() {
        loadRecordedDaysTask?.cancel()

        guard let child = selectedChild else {
            recordedDays = []
            return
        }

        let cal = Calendar.current
        let monthStart = RecordViewModel.startOfMonth(displayedMonth)
        guard let monthEnd = cal.date(byAdding: DateComponents(month: 1, second: -1), to: monthStart) else {
            return
        }

        loadRecordedDaysTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let records = try await self.helpRecordRepository.findByDateRange(from: monthStart, to: monthEnd)
                guard !Task.isCancelled else { return }
                let days = Set(
                    records
                        .filter { $0.childId == child.id }
                        .map { cal.component(.day, from: $0.recordedAt) }
                )
                await MainActor.run {
                    self.recordedDays = days
                }
            } catch {
                // 取得失敗は無視 (UX 影響低・既存 errorMessage を上書きしない)
            }
        }
    }

    func canGoToNextMonth(today: Date = Date()) -> Bool {
        displayedMonth < RecordViewModel.startOfMonth(today)
    }

    @MainActor
    func goToPreviousMonth() {
        let cal = Calendar.current
        guard let prev = cal.date(byAdding: .month, value: -1, to: displayedMonth) else { return }
        displayedMonth = RecordViewModel.startOfMonth(prev)
        loadRecordedDaysForDisplayedMonth()
    }

    @MainActor
    func goToNextMonth(today: Date = Date()) {
        guard canGoToNextMonth(today: today) else { return }
        let cal = Calendar.current
        guard let next = cal.date(byAdding: .month, value: 1, to: displayedMonth) else { return }
        displayedMonth = RecordViewModel.startOfMonth(next)
        loadRecordedDaysForDisplayedMonth()
    }

    @MainActor
    func selectDay(_ day: Int, today: Date = Date()) {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month], from: displayedMonth)
        comps.day = day
        guard let date = cal.date(from: comps) else { return }
        // 未来日は無視 (View 側でも disabled だが二重防御)
        if cal.startOfDay(for: date) > cal.startOfDay(for: today) { return }
        recordedDate = RecordViewModel.normalizeToNoon(date)
        // 旧 DatePicker .onChange 相当: 選択日の per-task 件数 (#73) を更新
        loadExistingCountsForCurrentDateAndChild()
    }

    /// 日をまたいで前面に戻ったとき、記録日が「前の今日」のままなら今日に合わせ直す (#354)。
    /// ViewModel はアプリが動いている間ずっと同じもの (#152) なので、合わせ直さないと
    /// 翌朝の記録が前の日 (月末なら前の月) に入る。親が意図して選んだ過去の日 (昨日など) は残す。
    /// 合わせ直したことは画面で知らせない (見出しは「今日のお手伝い」のまま正しくなる)。
    @MainActor
    func syncToTodayIfDayChanged() {
        let current = now()
        let today = Self.dayComponents(current)
        // 時計を戻された場合も「日が変わった」として扱う (`>` ではなく `!=`)
        guard today != lastSeenDay else { return }
        let previousDay = lastSeenDay
        lastSeenDay = today
        guard Self.dayComponents(recordedDate) == previousDay else { return }

        recordedDate = Self.normalizeToNoon(current)
        // カレンダーは前の今日の月を出していたときだけ今日の月へ移す (親が別の月を見ていたら動かさない)
        let shownMonth = Calendar.current.dateComponents([.year, .month], from: displayedMonth)
        if shownMonth.year == previousDay.year && shownMonth.month == previousDay.month {
            displayedMonth = Self.startOfMonth(current)
        }
        loadExistingCountsForCurrentDateAndChild()
        loadRecordedDaysForDisplayedMonth()
    }

    /// その日の 12:00 にそろえる。記録画面と記録の編集 (#346) で同じ値にするため共有する
    static func normalizeToNoon(_ date: Date) -> Date {
        let cal = Calendar.current
        let startOfDay = cal.startOfDay(for: date)
        return cal.date(byAdding: .hour, value: 12, to: startOfDay) ?? startOfDay
    }

    static func dayComponents(_ date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day], from: date)
    }

    static func startOfMonth(_ date: Date) -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: date)
        return cal.date(from: comps) ?? cal.startOfDay(for: date)
    }
}
