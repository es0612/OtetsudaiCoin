import XCTest
import CoreData
@testable import OtetsudaiCoin

/// #364: 消したお手伝い・子どもを指す記録を、Core Data に入れる前に止める
@MainActor
final class CoreDataHelpRecordRepositoryTests: XCTestCase {
    private var persistenceController: PersistenceController!
    private var repository: CoreDataHelpRecordRepository!
    private var childRepository: CoreDataChildRepository!
    private var taskRepository: CoreDataHelpTaskRepository!

    private let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
    private let dishes = HelpTask(id: UUID(), name: "お皿洗い", isActive: true, coinRate: 10)
    private let bath = HelpTask(id: UUID(), name: "お風呂を入れる", isActive: true, coinRate: 20)

    override func setUp() async throws {
        try await super.setUp()
        persistenceController = PersistenceController(inMemory: true)
        let context = persistenceController.container.viewContext
        repository = CoreDataHelpRecordRepository(context: context, persistenceController: persistenceController)
        childRepository = CoreDataChildRepository(context: context, persistenceController: persistenceController)
        taskRepository = CoreDataHelpTaskRepository(context: context, persistenceController: persistenceController)

        try await childRepository.save(child)
        try await taskRepository.save(dishes)
        try await taskRepository.save(bath)
    }

    override func tearDown() async throws {
        repository = nil
        childRepository = nil
        taskRepository = nil
        persistenceController = nil
        try await super.tearDown()
    }

    private func record(task: HelpTask, child: Child? = nil, day: Int = 15) -> HelpRecord {
        HelpRecord(
            id: UUID(),
            childId: (child ?? self.child).id,
            helpTaskId: task.id,
            recordedAt: Self.date(2026, 12, day)
        )
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    // MARK: - save

    func test_save_deletedTask_throwsHelpTaskNotFound() async throws {
        try await taskRepository.delete(dishes.id)

        do {
            try await repository.save(record(task: dishes))
            XCTFail("消したお手伝いの記録が保存できてしまった")
        } catch {
            XCTAssertEqual(error as? HelpRecordRepositoryError, .helpTaskNotFound)
        }
    }

    func test_save_deletedChild_throwsChildNotFound() async throws {
        let gone = Child(id: UUID(), name: "いない子", themeColor: "#33FF57")

        do {
            try await repository.save(record(task: dishes, child: gone))
            XCTFail("いない子どもの記録が保存できてしまった")
        } catch {
            XCTAssertEqual(error as? HelpRecordRepositoryError, .childNotFound)
        }
    }

    func test_save_deletedTask_thenValidSave_succeeds() async throws {
        // 1 回の失敗が、その後の正しい保存を止めないこと
        try await taskRepository.delete(dishes.id)
        try? await repository.save(record(task: dishes))

        let valid = record(task: bath)
        try await repository.save(valid)

        let all = try await repository.findAll()
        XCTAssertEqual(all.map(\.id), [valid.id])
        XCTAssertEqual(all.first?.helpTaskId, bath.id)
    }

    // MARK: - 画面に出す文言

    func test_notFoundErrors_showSelectAgainMessages() {
        // 英語の内部エラー文ではなく、選び直しを促す既存の文言を出す
        XCTAssertEqual(
            ErrorMessageConverter.convertToUserFriendlyMessage(HelpRecordRepositoryError.helpTaskNotFound),
            String(localized: "お手伝いタスクを選択してください")
        )
        XCTAssertEqual(
            ErrorMessageConverter.convertToUserFriendlyMessage(HelpRecordRepositoryError.childNotFound),
            String(localized: "お子様を選択してください")
        )
    }

    // MARK: - update

    func test_update_deletedTask_throwsAndKeepsOriginalRecord() async throws {
        let original = record(task: bath, day: 15)
        try await repository.save(original)
        try await taskRepository.delete(dishes.id)

        // 日付も一緒に変える: お手伝いが見つからないのに日付だけ書き換わる、を見逃さないため
        let edited = HelpRecord(
            id: original.id,
            childId: child.id,
            helpTaskId: dishes.id,
            recordedAt: Self.date(2026, 12, 20)
        )
        do {
            try await repository.update(edited)
            XCTFail("消したお手伝いへの付け替えが保存できてしまった")
        } catch {
            XCTAssertEqual(error as? HelpRecordRepositoryError, .helpTaskNotFound)
        }

        let found = try await repository.findById(original.id)
        XCTAssertEqual(found?.helpTaskId, bath.id)
        XCTAssertEqual(found?.recordedAt, original.recordedAt)
    }
}
