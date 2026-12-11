import Foundation

/// 記録が指す子ども・お手伝いが、保存の時点で見つからない (#364)。
/// 設定で消した後に、選んだままの状態から記録・編集したときに起きる
enum HelpRecordRepositoryError: LocalizedError, Equatable {
    case childNotFound
    case helpTaskNotFound

    /// 選び直しを促す。記録画面の未選択のときと同じ文言を使う
    var errorDescription: String? {
        switch self {
        case .childNotFound:
            return String(localized: "お子様を選択してください")
        case .helpTaskNotFound:
            return String(localized: "お手伝いタスクを選択してください")
        }
    }
}

protocol HelpRecordRepository {
    func save(_ helpRecord: HelpRecord) async throws
    func findById(_ id: UUID) async throws -> HelpRecord?
    func findAll() async throws -> [HelpRecord]
    func findByChildId(_ childId: UUID) async throws -> [HelpRecord]
    func findByChildIdInCurrentMonth(_ childId: UUID) async throws -> [HelpRecord]
    func findByDateRange(from startDate: Date, to endDate: Date) async throws -> [HelpRecord]
    func delete(_ id: UUID) async throws
    func update(_ helpRecord: HelpRecord) async throws
}