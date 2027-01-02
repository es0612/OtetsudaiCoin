import XCTest
@testable import OtetsudaiCoin

final class FamilyMonthSummaryTests: XCTestCase {
    private let calendar = Calendar.current
    private let taro = UUID()
    private let hanako = UUID()
    private let dishes = HelpTask(id: UUID(), name: "お皿洗い", isActive: true, coinRate: 20)

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func record(_ childId: UUID, _ date: Date, rate: Int? = nil) -> HelpRecord {
        HelpRecord(id: UUID(), childId: childId, helpTaskId: dishes.id, recordedAt: date, coinRate: rate)
    }

    private func make(_ records: [UUID: [HelpRecord]], today: Date) -> FamilyMonthSummary {
        FamilyMonthSummary.make(
            childIds: [taro, hanako], recordsByChild: records, tasks: [dishes],
            calculator: AllowanceCalculator(), today: today
        )
    }

    func testEachChildAndFamilyTotal() {
        let today = day(2027, 1, 10)
        let summary = make([
            taro: [record(taro, day(2027, 1, 9)), record(taro, today, rate: 50)],
            hanako: [record(hanako, day(2027, 1, 3))]
        ], today: today)

        XCTAssertEqual(summary.summary(for: taro), ChildMonthSummary(childId: taro, coins: 70, recordCount: 2, streakDays: 2))
        XCTAssertEqual(summary.summary(for: hanako), ChildMonthSummary(childId: hanako, coins: 20, recordCount: 1, streakDays: 0))
        XCTAssertEqual(summary.totalCoins, 90)
    }

    /// 年をまたいだ 1/1: コインと回数は今月分だけ、連続の日数は先月から続けて数える
    func testYearBoundary_countsCoinsThisMonthOnly_butStreakAcrossMonths() {
        let today = day(2027, 1, 1)
        let summary = make([
            taro: [record(taro, day(2026, 12, 30)), record(taro, day(2026, 12, 31)), record(taro, today)]
        ], today: today)

        XCTAssertEqual(summary.summary(for: taro), ChildMonthSummary(childId: taro, coins: 20, recordCount: 1, streakDays: 3))
    }

    /// 去年の同じ月の記録を、今月に混ぜない
    func testSameMonthOfLastYearIsNotThisMonth() {
        let summary = make([taro: [record(taro, day(2026, 1, 10))]], today: day(2027, 1, 10))
        XCTAssertEqual(summary.totalCoins, 0)
    }

    func testChildWithoutRecordsIsZero() {
        let summary = make([:], today: day(2027, 1, 10))
        XCTAssertEqual(summary.summary(for: taro), ChildMonthSummary(childId: taro, coins: 0, recordCount: 0, streakDays: 0))
        XCTAssertNil(summary.summary(for: UUID()))
    }

    // MARK: - 絵のコインの枚数

    func testCoinPile_zeroIsEmpty_andSmallestAmountShowsOne() {
        XCTAssertEqual(CoinPile.inJar(amount: 0), 0)
        XCTAssertEqual(CoinPile.inJar(amount: -5), 0)
        XCTAssertEqual(CoinPile.inJar(amount: 1), 1)
        XCTAssertEqual(CoinPile.inStack(amount: 1), 1)
    }

    func testCoinPile_neverDecreases_andStaysWithinLimit() {
        var previous = 0
        for amount in stride(from: 0, through: 20_000, by: 10) {
            let count = CoinPile.inJar(amount: amount)
            XCTAssertGreaterThanOrEqual(count, previous, "\(amount) コインで枚数が減った")
            XCTAssertLessThanOrEqual(count, 36)
            previous = count
        }
        XCTAssertEqual(CoinPile.inJar(amount: 300), 18)
    }
}
