import Foundation

struct HelpRecord: Equatable {
    let id: UUID
    let childId: UUID
    let helpTaskId: UUID
    let recordedAt: Date
    /// 記録した時の単価。この項目ができる前の記録は nil (#310)
    let coinRate: Int?
    
    init(id: UUID, childId: UUID, helpTaskId: UUID, recordedAt: Date, coinRate: Int? = nil) {
        self.id = id
        self.childId = childId
        self.helpTaskId = helpTaskId
        self.recordedAt = recordedAt
        self.coinRate = coinRate
    }

    /// この記録の額。記録した時の単価があればそれを使い、無ければお手伝いの今の単価を使う (#310)
    func earnedCoins(currentRate: Int) -> Int {
        coinRate ?? currentRate
    }
    
    static func == (lhs: HelpRecord, rhs: HelpRecord) -> Bool {
        return lhs.id == rhs.id
    }
    
    func isInCurrentMonth() -> Bool {
        let calendar = Calendar.current
        let now = Date()
        return calendar.isDate(recordedAt, equalTo: now, toGranularity: .month)
    }
    
    func isToday() -> Bool {
        let calendar = Calendar.current
        let now = Date()
        return calendar.isDate(recordedAt, inSameDayAs: now)
    }
    
    static func filterForChildInCurrentMonth(records: [HelpRecord], childId: UUID) -> [HelpRecord] {
        return records.filter { record in
            record.childId == childId && record.isInCurrentMonth()
        }
    }
}