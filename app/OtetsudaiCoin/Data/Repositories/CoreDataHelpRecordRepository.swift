import Foundation
import CoreData

@MainActor
class CoreDataHelpRecordRepository: HelpRecordRepository {
    private let context: NSManagedObjectContext
    private let persistenceController: PersistenceController
    
    init(context: NSManagedObjectContext, persistenceController: PersistenceController = .shared) {
        self.context = context
        self.persistenceController = persistenceController
    }
    
    func save(_ helpRecord: HelpRecord) async throws {
        // 子ども・お手伝いは必須の関連。見つからないまま記録を context に入れると
        // 保存が検証エラーになるので、入れる前に確かめる (#364)
        let (cdChild, cdHelpTask) = try fetchChildAndTask(for: helpRecord)

        let cdHelpRecord = CDHelpRecord(context: context)
        cdHelpRecord.id = helpRecord.id
        cdHelpRecord.recordedAt = helpRecord.recordedAt
        cdHelpRecord.coinRate = helpRecord.coinRate.map { NSNumber(value: $0) }
        cdHelpRecord.child = cdChild
        cdHelpRecord.helpTask = cdHelpTask

        try persistenceController.saveContext()
    }

    private func fetchChildAndTask(for helpRecord: HelpRecord) throws -> (CDChild, CDHelpTask) {
        let childRequest: NSFetchRequest<CDChild> = CDChild.fetchRequest()
        childRequest.predicate = NSPredicate(format: "id == %@", helpRecord.childId as CVarArg)
        childRequest.fetchLimit = 1
        guard let cdChild = try context.fetch(childRequest).first else {
            throw HelpRecordRepositoryError.childNotFound
        }

        let taskRequest: NSFetchRequest<CDHelpTask> = CDHelpTask.fetchRequest()
        taskRequest.predicate = NSPredicate(format: "id == %@", helpRecord.helpTaskId as CVarArg)
        taskRequest.fetchLimit = 1
        guard let cdHelpTask = try context.fetch(taskRequest).first else {
            throw HelpRecordRepositoryError.helpTaskNotFound
        }

        return (cdChild, cdHelpTask)
    }
    
    func findById(_ id: UUID) async throws -> HelpRecord? {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        
        let results = try context.fetch(request)
        return results.first?.toDomain()
    }
    
    func findAll() async throws -> [HelpRecord] {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        let results = try context.fetch(request)
        return results.compactMap { $0.toDomain() }
    }
    
    func findByChildId(_ childId: UUID) async throws -> [HelpRecord] {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "child.id == %@", childId as CVarArg)
        let results = try context.fetch(request)
        return results.compactMap { $0.toDomain() }
    }
    
    func findByChildIdInCurrentMonth(_ childId: UUID) async throws -> [HelpRecord] {
        let calendar = Calendar.current
        let now = Date()
        let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let endOfMonth = calendar.dateInterval(of: .month, for: now)?.end ?? now
        
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "child.id == %@ AND recordedAt >= %@ AND recordedAt < %@", 
                                      childId as CVarArg, startOfMonth as CVarArg, endOfMonth as CVarArg)
        let results = try context.fetch(request)
        return results.compactMap { $0.toDomain() }
    }
    
    func findByDateRange(from startDate: Date, to endDate: Date) async throws -> [HelpRecord] {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "recordedAt >= %@ AND recordedAt <= %@", 
                                      startDate as CVarArg, endDate as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "recordedAt", ascending: false)]
        let results = try context.fetch(request)
        return results.compactMap { $0.toDomain() }
    }
    
    func delete(_ id: UUID) async throws {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        
        let results = try context.fetch(request)
        for result in results {
            context.delete(result)
        }
        
        try persistenceController.saveContext()
    }
    
    func update(_ helpRecord: HelpRecord) async throws {
        let request: NSFetchRequest<CDHelpRecord> = CDHelpRecord.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", helpRecord.id as CVarArg)
        request.fetchLimit = 1
        
        let results = try context.fetch(request)
        if let cdHelpRecord = results.first {
            // 見つからないときは、日付だけが書き換わらないよう、何も変える前に止める (#364)
            let (cdChild, cdHelpTask) = try fetchChildAndTask(for: helpRecord)

            cdHelpRecord.recordedAt = helpRecord.recordedAt
            cdHelpRecord.coinRate = helpRecord.coinRate.map { NSNumber(value: $0) }
            cdHelpRecord.child = cdChild
            cdHelpRecord.helpTask = cdHelpTask

            try persistenceController.saveContext()
        }
    }
}

extension CDHelpRecord {
    func toDomain() -> HelpRecord? {
        guard let id = self.id,
              let recordedAt = self.recordedAt,
              let childId = self.child?.id,
              let helpTaskId = self.helpTask?.id else {
            return nil
        }
        
        return HelpRecord(
            id: id,
            childId: childId,
            helpTaskId: helpTaskId,
            recordedAt: recordedAt,
            coinRate: self.coinRate?.intValue
        )
    }
}