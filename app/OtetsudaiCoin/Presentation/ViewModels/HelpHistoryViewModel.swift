import Foundation

@MainActor
@Observable
class HelpHistoryViewModel: BaseViewModel {
    var helpRecords: [HelpRecordWithDetails] = []
    var selectedChild: Child?
    var selectedPeriod: HistoryPeriod = .last3Months
    // isLoading / errorMessage は BaseViewModel から継承（successMessage も継承するが本 VM では未使用）

    private let helpRecordRepository: HelpRecordRepository
    private let helpTaskRepository: HelpTaskRepository
    private let childRepository: ChildRepository
    private var loadHistoryTask: Task<Void, Never>?

    init(
        helpRecordRepository: HelpRecordRepository,
        helpTaskRepository: HelpTaskRepository,
        childRepository: ChildRepository
    ) {
        self.helpRecordRepository = helpRecordRepository
        self.helpTaskRepository = helpTaskRepository
        self.childRepository = childRepository
        super.init()

        // 初期データは View 側の .task で loadInitialData() を明示呼び出しする責務に変更（#32）
    }

    // データ更新の自動監視（BaseViewModel.init から呼ばれる）。
    // 手書きの NotificationCenter 購読を NotificationManager の observe* ヘルパへ統一。
    override func setupNotificationListeners() {
        NotificationManager.shared.observeHelpRecordUpdates(
            action: { [weak self] in
                Task { @MainActor in
                    self?.loadHelpHistory()
                }
            },
            cancellables: &cancellables
        )
    }

    func loadHelpHistory() {
        guard let child = selectedChild else { return }
        
        // 実行中のタスクをキャンセル
        loadHistoryTask?.cancel()

        setLoading(true)

        loadHistoryTask = Task {
            do {
                let dateRange = selectedPeriod.dateRange()
                let records = try await helpRecordRepository.findByChildId(child.id)
                    .filter { record in
                        dateRange.contains(record.recordedAt)
                    }
                    .sorted { $0.recordedAt > $1.recordedAt }
                
                // タスクがキャンセルされていないか確認
                guard !Task.isCancelled else { return }
                
                // 詳細情報を取得（バッチ処理で最適化）
                let allTasks = try await helpTaskRepository.findAll()
                let taskMap = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
                
                let recordsWithDetails: [HelpRecordWithDetails] = records.compactMap { record in
                    guard let task = taskMap[record.helpTaskId] else { return nil }
                    return HelpRecordWithDetails(
                        helpRecord: record,
                        child: child,
                        task: task
                    )
                }
                
                // 最終的なキャンセル確認
                guard !Task.isCancelled else { return }
                
                helpRecords = recordsWithDetails
                setLoading(false)
            } catch {
                guard !Task.isCancelled else { return }
                setUserFriendlyError(error)
            }
        }
    }
    
    func selectChild(_ child: Child) {
        selectedChild = child
        loadHelpHistory()
    }
    
    func selectPeriod(_ period: HistoryPeriod) {
        selectedPeriod = period
        
        // 子供が未選択の場合は初期データを読み込み
        if selectedChild == nil {
            Task {
                await loadInitialData()
            }
        } else {
            loadHelpHistory()
        }
    }
    
    func deleteRecord(_ recordId: UUID) {
        Task {
            do {
                try await helpRecordRepository.delete(recordId)
                loadHelpHistory()
                // データ更新通知（NotificationManager 経由に統一）
                NotificationManager.shared.notifyHelpRecordUpdated()
            } catch {
                setUserFriendlyError(error)
            }
        }
    }

    // MARK: - 初期データ読み込み
    
    /// 初期データの読み込み（最初の子供を自動選択）
    func loadInitialData() async {
        do {
            let children = try await childRepository.findAll()
            
            // 子供が未選択かつ利用可能な子供がいる場合、最初の子供を選択
            if selectedChild == nil, let firstChild = children.first {
                selectedChild = firstChild
                loadHelpHistory()
            } else if selectedChild != nil {
                // 既に子供が選択されている場合は履歴をロード
                loadHelpHistory()
            }
        } catch {
            setUserFriendlyError(error)
        }
    }
}

// MARK: - サポートモデル

struct HelpRecordWithDetails: Identifiable {
    let helpRecord: HelpRecord
    let child: Child
    let task: HelpTask
    
    var id: UUID {
        return helpRecord.id
    }
    
    var earnedCoins: Int {
        return helpRecord.earnedCoins(currentRate: task.coinRate)
    }
}

enum HistoryPeriod: String, CaseIterable {
    case thisWeek = "今週"
    case thisMonth = "今月"
    case last3Months = "過去3か月"
    case all = "全期間"

    /// 画面に表示する期間名 (#301)。rawValue は日本語の識別子のままにし、表示はローカライズ済みの文字列を使う。
    var title: String {
        switch self {
        case .thisWeek: return String(localized: "今週")
        case .thisMonth: return String(localized: "今月")
        case .last3Months: return String(localized: "過去3か月")
        case .all: return String(localized: "全期間")
        }
    }
    
    /// 期間を「始まり以上・明日の 0:00 未満」の半開区間で返す (#333)。
    /// 記録画面からの記録はその日の 12:00 で保存される (`RecordViewModel.normalizeToNoon`) ので、
    /// 終わりを「今の時刻」にすると、午前中は今日の記録が履歴に出ない。
    func dateRange(now: Date = Date()) -> Range<Date> {
        let calendar = Calendar.current
        let startOfTomorrow = calendar.dateInterval(of: .day, for: now)?.end ?? now
        
        switch self {
        case .thisWeek:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return startOfWeek..<startOfTomorrow
            
        case .thisMonth:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            return startOfMonth..<startOfTomorrow
            
        case .last3Months:
            let threeMonthsAgo = calendar.date(byAdding: .month, value: -3, to: now) ?? now
            let startOfThreeMonthsAgo = calendar.dateInterval(of: .month, for: threeMonthsAgo)?.start ?? threeMonthsAgo
            return startOfThreeMonthsAgo..<startOfTomorrow
            
        case .all:
            let distantPast = calendar.date(byAdding: .year, value: -10, to: now) ?? now
            return distantPast..<startOfTomorrow
        }
    }
}