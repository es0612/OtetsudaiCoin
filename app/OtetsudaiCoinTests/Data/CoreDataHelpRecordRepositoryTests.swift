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

    // MARK: - 記録した時の単価 (#310)

    private func record(task: HelpTask, day: Int, coinRate: Int?) -> HelpRecord {
        HelpRecord(
            id: UUID(),
            childId: child.id,
            helpTaskId: task.id,
            recordedAt: Self.date(2026, 11, day),
            coinRate: coinRate
        )
    }

    func test_save_keepsCoinRate() async throws {
        let withRate = record(task: dishes, day: 10, coinRate: 15)
        let withoutRate = record(task: dishes, day: 11, coinRate: nil)
        try await repository.save(withRate)
        try await repository.save(withoutRate)

        let foundWithRate = try await repository.findById(withRate.id)
        let foundWithoutRate = try await repository.findById(withoutRate.id)
        XCTAssertEqual(foundWithRate?.coinRate, 15)
        XCTAssertNotNil(foundWithoutRate)
        XCTAssertNil(foundWithoutRate?.coinRate, "単価の無い記録は 0 ではなく nil で読める")
    }

    func test_update_replacesCoinRate() async throws {
        let original = record(task: dishes, day: 10, coinRate: 10)
        try await repository.save(original)

        try await repository.update(HelpRecord(
            id: original.id,
            childId: child.id,
            helpTaskId: bath.id,
            recordedAt: original.recordedAt,
            coinRate: 20
        ))

        let found = try await repository.findById(original.id)
        XCTAssertEqual(found?.helpTaskId, bath.id)
        XCTAssertEqual(found?.coinRate, 20)
    }

    func test_changeTaskRate_fillsOldRateOnlyIntoEmptyRecordsOfThatTask() async throws {
        let empty = record(task: dishes, day: 10, coinRate: nil)
        let filled = record(task: dishes, day: 11, coinRate: 5)
        let otherTask = record(task: bath, day: 12, coinRate: nil)
        for item in [empty, filled, otherTask] {
            try await repository.save(item)
        }

        try await taskRepository.update(dishes.updateCoinRate(30))

        let rates = Dictionary(uniqueKeysWithValues: try await repository.findAll().map { ($0.id, $0.coinRate) })
        XCTAssertEqual(rates.count, 3)
        XCTAssertEqual(rates[empty.id], .some(10), "空の記録には、変える前の単価が入る")
        XCTAssertEqual(rates[filled.id], .some(5), "単価のある記録は書き換えない")
        XCTAssertEqual(rates[otherTask.id], .some(nil), "ほかのお手伝いの記録には触らない")
    }

    func test_changeTaskRateTwice_keepsFirstRate() async throws {
        let empty = record(task: dishes, day: 10, coinRate: nil)
        try await repository.save(empty)

        try await taskRepository.update(dishes.updateCoinRate(30))
        try await taskRepository.update(dishes.updateCoinRate(50))

        let found = try await repository.findById(empty.id)
        XCTAssertEqual(found?.coinRate, 10)
    }

    func test_updateTaskWithoutRateChange_leavesRecordsEmpty() async throws {
        let empty = record(task: dishes, day: 10, coinRate: nil)
        try await repository.save(empty)

        try await taskRepository.update(dishes.updatingIcon("🍽️"))

        let found = try await repository.findById(empty.id)
        XCTAssertNotNil(found)
        XCTAssertNil(found?.coinRate)
    }

    /// 200 コインを払い終えた月は、後から単価を 10 → 20 に上げても未払いに戻らない
    func test_paidMonth_staysPaidAfterRateChange() async throws {
        for day in 1...20 {
            try await repository.save(record(task: dishes, day: day, coinRate: nil))
        }
        let payment = AllowancePayment(
            id: UUID(), childId: child.id, amount: 200, month: 11, year: 2026, paidAt: Self.date(2026, 11, 30)
        )

        try await taskRepository.update(dishes.updateCoinRate(20))

        let unpaidPeriods = UnpaidAllowanceDetectorService().detectUnpaidPeriods(
            childId: child.id,
            helpRecords: try await repository.findAll(),
            payments: [payment],
            tasks: try await taskRepository.findAll(),
            referenceDate: Self.date(2026, 12, 15)
        )
        XCTAssertEqual(unpaidPeriods.count, 0)
    }
}
