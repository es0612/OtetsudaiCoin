import XCTest
@testable import OtetsudaiCoin

final class UnpaidAllowanceDetectorServiceTests: XCTestCase {
    
    var detector: UnpaidAllowanceDetectorService!
    var calendar: Calendar!
    
    override func setUp() {
        super.setUp()
        detector = UnpaidAllowanceDetectorService()
        calendar = Calendar.current
    }
    
    override func tearDown() {
        detector = nil
        calendar = nil
        super.tearDown()
    }
    
    func testDetectUnpaidPeriodsWithNoData() {
        let childId = UUID()
        let records: [HelpRecord] = []
        let payments: [AllowancePayment] = []
        let tasks: [HelpTask] = []
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: payments,
            tasks: tasks
        )
        
        XCTAssertEqual(unpaidPeriods.count, 0)
    }
    
    func testDetectUnpaidPeriodsWithCurrentMonthOnly() {
        let childId = UUID()
        let helpTaskId = UUID()
        let now = Date()
        
        let record = HelpRecord(
            id: UUID(),
            childId: childId,
            helpTaskId: helpTaskId,
            recordedAt: now
        )
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: [record],
            payments: [],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 0)
    }
    
    func testDetectUnpaidPeriodsWithLastMonth() {
        let childId = UUID()
        let helpTaskId = UUID()
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: Date())!
        
        let record = HelpRecord(
            id: UUID(),
            childId: childId,
            helpTaskId: helpTaskId,
            recordedAt: lastMonth
        )
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: [record],
            payments: [],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 1)
        let unpaidPeriod = unpaidPeriods.first!
        XCTAssertEqual(unpaidPeriod.childId, childId)
        XCTAssertEqual(unpaidPeriod.expectedAmount, 10)
        
        let lastMonthComponents = calendar.dateComponents([.year, .month], from: lastMonth)
        XCTAssertEqual(unpaidPeriod.year, lastMonthComponents.year!)
        XCTAssertEqual(unpaidPeriod.month, lastMonthComponents.month!)
    }
    
    /// #279: おまけ（bonusAmount）は未払いを埋めない。検出は amount だけを読む。
    /// 今の実装は amount しか読まないので最初から GREEN になる見込み。これは制約の回帰の囲い。
    func testDetectUnpaidIgnoresBonusAmount() {
        let childId = UUID()
        let helpTaskId = UUID()
        // 先月の固定日 15 日（今月 15 日から月を引くので年境界でも先月になる）
        var thisMonth15Comps = calendar.dateComponents([.year, .month], from: Date())
        thisMonth15Comps.day = 15
        thisMonth15Comps.hour = 12
        let thisMonth15 = calendar.date(from: thisMonth15Comps)!
        let lastMonth15 = calendar.date(byAdding: .month, value: -1, to: thisMonth15)!
        let lastMonth = calendar.dateComponents([.year, .month], from: lastMonth15)

        let records = [
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: lastMonth15),
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: lastMonth15)
        ]
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 100)
        let payment = AllowancePayment(
            id: UUID(),
            childId: childId,
            amount: 100,
            month: lastMonth.month!,
            year: lastMonth.year!,
            paidAt: lastMonth15,
            bonusAmount: 500,
            bonusStampKey: "effort"
        )

        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: [payment],
            tasks: [task]
        )

        XCTAssertEqual(unpaidPeriods.count, 1, "おまけ 500 があっても、稼ぎ 200 に対して 100 しか払っていない")
        XCTAssertEqual(unpaidPeriods.first?.expectedAmount, 100, "未払いは 200 - 100。おまけで埋めない")
    }

    func testDetectUnpaidPeriodsWithMultipleUnpaidMonths() {
        let childId = UUID()
        let helpTaskId = UUID()
        let twoMonthsAgo = calendar.date(byAdding: .month, value: -2, to: Date())!
        let threeMonthsAgo = calendar.date(byAdding: .month, value: -3, to: Date())!
        
        let records = [
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: twoMonthsAgo),
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: threeMonthsAgo)
        ]
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: [],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 2)
        
        let sortedPeriods = unpaidPeriods.sorted { period1, period2 in
            if period1.year != period2.year {
                return period1.year > period2.year
            }
            return period1.month > period2.month
        }
        
        let twoMonthsAgoComponents = calendar.dateComponents([.year, .month], from: twoMonthsAgo)
        let threeMonthsAgoComponents = calendar.dateComponents([.year, .month], from: threeMonthsAgo)
        
        XCTAssertEqual(sortedPeriods[0].year, twoMonthsAgoComponents.year!)
        XCTAssertEqual(sortedPeriods[0].month, twoMonthsAgoComponents.month!)
        XCTAssertEqual(sortedPeriods[1].year, threeMonthsAgoComponents.year!)
        XCTAssertEqual(sortedPeriods[1].month, threeMonthsAgoComponents.month!)
    }
    
    func testDetectUnpaidPeriodsWithPartialPayment() {
        let childId = UUID()
        let helpTaskId = UUID()
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: Date())!
        let lastMonthComponents = calendar.dateComponents([.year, .month], from: lastMonth)
        
        let records = [
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: lastMonth),
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: lastMonth)
        ]
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let partialPayment = AllowancePayment(
            id: UUID(),
            childId: childId,
            amount: 10,
            month: lastMonthComponents.month!,
            year: lastMonthComponents.year!,
            paidAt: Date()
        )
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: [partialPayment],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 1)
        let unpaidPeriod = unpaidPeriods.first!
        XCTAssertEqual(unpaidPeriod.expectedAmount, 10)
    }
    
    func testDetectUnpaidPeriodsWithFullPayment() {
        let childId = UUID()
        let helpTaskId = UUID()
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: Date())!
        let lastMonthComponents = calendar.dateComponents([.year, .month], from: lastMonth)
        
        let record = HelpRecord(
            id: UUID(),
            childId: childId,
            helpTaskId: helpTaskId,
            recordedAt: lastMonth
        )
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let fullPayment = AllowancePayment(
            id: UUID(),
            childId: childId,
            amount: 10,
            month: lastMonthComponents.month!,
            year: lastMonthComponents.year!,
            paidAt: Date()
        )
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: [record],
            payments: [fullPayment],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 0)
    }
    
    func testDetectUnpaidPeriodsExcludesCurrentMonth() {
        let childId = UUID()
        let helpTaskId = UUID()
        let now = Date()
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: Date())!
        
        let records = [
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: now),
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: lastMonth)
        ]
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 10)
        
        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: [],
            tasks: [task]
        )
        
        XCTAssertEqual(unpaidPeriods.count, 1)
        
        let lastMonthComponents = calendar.dateComponents([.year, .month], from: lastMonth)
        let unpaidPeriod = unpaidPeriods.first!
        XCTAssertEqual(unpaidPeriod.year, lastMonthComponents.year!)
        XCTAssertEqual(unpaidPeriod.month, lastMonthComponents.month!)
    }

    // #332: 支払いリマインドは「通知を出す日」を基準に、その月だけを飛ばす
    func testReferenceDateSkipsOnlyItsOwnMonth() {
        let childId = UUID()
        let helpTaskId = UUID()
        let november15 = calendar.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12))!
        let december15 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 12))!
        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!

        let records = [
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: november15),
            HelpRecord(id: UUID(), childId: childId, helpTaskId: helpTaskId, recordedAt: december15)
        ]
        let task = HelpTask(id: helpTaskId, name: "テストタスク", isActive: true, coinRate: 100)

        let unpaidPeriods = detector.detectUnpaidPeriods(
            childId: childId,
            helpRecords: records,
            payments: [],
            tasks: [task],
            referenceDate: reference
        )

        XCTAssertEqual(unpaidPeriods.count, 1)
        XCTAssertEqual(unpaidPeriods.first?.year, 2026)
        XCTAssertEqual(unpaidPeriods.first?.month, 11)
        XCTAssertEqual(unpaidPeriods.first?.expectedAmount, 100)
    }
}