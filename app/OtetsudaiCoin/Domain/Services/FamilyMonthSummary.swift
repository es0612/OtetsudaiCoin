import Foundation

/// 子ども 1 人の、今月のお手伝いのまとめ（ホームの札に出す）
struct ChildMonthSummary: Equatable {
    let childId: UUID
    let coins: Int
    let recordCount: Int
    /// 続けてお手伝いした日数。月をまたいで数える (#311)
    let streakDays: Int
}

/// 家族みんなの今月のまとめ (#149)。子どもを選ぶ前のホームに出す
struct FamilyMonthSummary: Equatable {
    let children: [ChildMonthSummary]

    static let empty = FamilyMonthSummary(children: [])

    var totalCoins: Int { children.reduce(0) { $0 + $1.coins } }

    func summary(for childId: UUID) -> ChildMonthSummary? {
        children.first { $0.childId == childId }
    }

    /// - Parameter recordsByChild: 子どもごとの全記録（今月分だけではない。連続の日数が月をまたぐため）
    static func make(
        childIds: [UUID],
        recordsByChild: [UUID: [HelpRecord]],
        tasks: [HelpTask],
        calculator: AllowanceCalculator,
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> FamilyMonthSummary {
        FamilyMonthSummary(children: childIds.map { childId in
            let records = recordsByChild[childId] ?? []
            let thisMonth = records.filter { calendar.isDate($0.recordedAt, equalTo: today, toGranularity: .month) }
            return ChildMonthSummary(
                childId: childId,
                coins: calculator.calculateMonthlyAllowance(records: thisMonth, tasks: tasks),
                recordCount: thisMonth.count,
                streakDays: calculator.calculateConsecutiveDays(records: records, today: today)
            )
        })
    }
}

/// コインの額を、絵の枚数に直す。額が増えるほど枚数も増えるが、上限に近づくほどゆっくりになる
/// （1 回 10 コインの家でも 100 コインの家でも、月の途中で絵が満杯にならないように）
enum CoinPile {
    /// - Parameter half: この額で、上限の半分の枚数になる
    static func visibleCoins(amount: Int, limit: Int, half: Int) -> Int {
        guard amount > 0, limit > 0, half > 0 else { return 0 }
        let filled = Double(limit) * Double(amount) / Double(amount + half)
        return min(limit, max(1, Int(filled.rounded())))
    }

    static func inJar(amount: Int) -> Int { visibleCoins(amount: amount, limit: 36, half: 300) }
    static func inStack(amount: Int) -> Int { visibleCoins(amount: amount, limit: 10, half: 200) }
}
