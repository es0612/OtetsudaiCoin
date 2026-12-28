import XCTest
@testable import OtetsudaiCoin

final class MonthlySummaryViewModelTests: XCTestCase {

    private var viewModel: MonthlySummaryViewModel!
    private var mockChildRepository: MockChildRepository!
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var mockAllowancePaymentRepository: MockAllowancePaymentRepository!
    private var child: Child!

    @MainActor
    override func setUp() {
        super.setUp()
        mockChildRepository = MockChildRepository()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        mockAllowancePaymentRepository = MockAllowancePaymentRepository()

        child = Child(id: UUID(), name: "さくら", themeColor: "#FF6B6B")

        viewModel = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository
        )
    }

    override func tearDown() {
        viewModel = nil
        mockAllowancePaymentRepository = nil
        mockHelpTaskRepository = nil
        mockHelpRecordRepository = nil
        mockChildRepository = nil
        child = nil
        super.tearDown()
    }

    // #54: init 終端で isLoading=true を defensive に立てる。
    // 画面表示直後の empty state（「データがありません」）gap を避けるため。
    // actual load の kick 責務は HomeView.monthlySummaryView(for:) の .onAppear に集中（二重起動回避）。
    @MainActor
    func testInitSetsIsLoadingDefensively() {
        let freshViewModel = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository
        )

        // 旧設計は init 直後 isLoading=false（empty state が見える）
        // 新設計: init 直後から isLoading=true（ProgressView が見える）
        XCTAssertTrue(freshViewModel.isLoading, "init 直後は defensive に isLoading=true でなければならない")
        XCTAssertNil(freshViewModel.snapshot, "snapshot は init 直後は nil")
    }

    @MainActor
    func testInitialMonthIsCurrentMonth() {
        let cal = Calendar.current
        let nowComps = cal.dateComponents([.year, .month], from: Date())
        let modelComps = cal.dateComponents([.year, .month], from: viewModel.selectedMonth)

        XCTAssertEqual(modelComps.year, nowComps.year)
        XCTAssertEqual(modelComps.month, nowComps.month)
    }

    @MainActor
    func testGoToPreviousMonthDecrements() {
        let initial = viewModel.selectedMonth

        viewModel.goToPreviousMonth()

        let cal = Calendar.current
        let expected = cal.date(byAdding: .month, value: -1, to: initial)!
        let actualComps = cal.dateComponents([.year, .month], from: viewModel.selectedMonth)
        let expectedComps = cal.dateComponents([.year, .month], from: expected)

        XCTAssertEqual(actualComps.year, expectedComps.year)
        XCTAssertEqual(actualComps.month, expectedComps.month)
    }

    @MainActor
    func testCannotGoBeyondTwelveMonthsAgo() {
        for _ in 0..<12 {
            viewModel.goToPreviousMonth()
        }
        let twelveMonthsAgo = viewModel.selectedMonth

        viewModel.goToPreviousMonth()

        XCTAssertEqual(
            Calendar.current.dateComponents([.year, .month], from: viewModel.selectedMonth),
            Calendar.current.dateComponents([.year, .month], from: twelveMonthsAgo),
            "12 ヶ月前を超えて遷移してはいけない"
        )
    }

    @MainActor
    func testCannotGoToFutureMonth() {
        let initial = viewModel.selectedMonth

        viewModel.goToNextMonth()

        XCTAssertEqual(
            Calendar.current.dateComponents([.year, .month], from: viewModel.selectedMonth),
            Calendar.current.dateComponents([.year, .month], from: initial)
        )
    }

    @MainActor
    func testLoadMonthPopulatesSnapshot() async {
        let cal = Calendar.current
        let now = Date()
        let thisMonth = cal.dateComponents([.year, .month], from: now)

        let dishesId = UUID()
        let dishes = HelpTask(id: dishesId, name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [dishes]

        var c1 = thisMonth
        c1.day = 3
        c1.hour = 12
        var c2 = thisMonth
        c2.day = 5
        c2.hour = 12

        let r1 = HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c1)!)
        let r2 = HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c2)!)
        mockHelpRecordRepository.records = [r1, r2]

        mockAllowancePaymentRepository.payments = []

        await viewModel.loadMonth()

        XCTAssertNotNil(viewModel.snapshot)
        let snap = viewModel.snapshot!
        XCTAssertEqual(snap.totalCount, 2)
        XCTAssertEqual(snap.totalCoins, 200)
        XCTAssertEqual(snap.taskBreakdown.count, 1)
        XCTAssertEqual(snap.taskBreakdown.first?.name, "皿洗い")
        XCTAssertEqual(snap.taskBreakdown.first?.count, 2)
        XCTAssertEqual(snap.highlights.consecutiveDayStreak, 1)
        XCTAssertEqual(snap.paymentStatus, .unpaid)
        // monthLabel は locale 依存 (en: "August 2026" は数字の月を含まない) ため、
        // 数字 contains ではなく helper と同一出力であることを assert する。
        let expectedLabel = MonthlySummaryViewModel.monthLabel(
            year: thisMonth.year!, month: thisMonth.month!, locale: Locale.current
        )
        XCTAssertEqual(snap.monthLabel, expectedLabel, "rendered: \(snap.monthLabel)")
    }

    @MainActor
    func testPaymentStatusReflectsAllowancePayment() async {
        let cal = Calendar.current
        let now = Date()
        let thisMonth = cal.dateComponents([.year, .month], from: now)

        let dishesId = UUID()
        let dishes = HelpTask(id: dishesId, name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [dishes]

        var c1 = thisMonth
        c1.day = 3
        c1.hour = 12
        let r1 = HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c1)!)
        mockHelpRecordRepository.records = [r1]

        let payment = AllowancePayment(
            id: UUID(),
            childId: child.id,
            amount: 100,
            month: thisMonth.month!,
            year: thisMonth.year!,
            paidAt: Date()
        )
        mockAllowancePaymentRepository.payments = [payment]

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .paid)
    }

    @MainActor
    func testPayCurrentMonthSavesPaymentAndMarksPaid() async {
        let cal = Calendar.current
        let thisMonth = cal.dateComponents([.year, .month], from: Date())

        let dishesId = UUID()
        mockHelpTaskRepository.tasks = [HelpTask(id: dishesId, name: "皿洗い", isActive: true, coinRate: 100)]

        var c1 = thisMonth; c1.day = 3; c1.hour = 12
        var c2 = thisMonth; c2.day = 5; c2.hour = 12
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c1)!),
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c2)!)
        ]
        mockAllowancePaymentRepository.payments = []

        await viewModel.loadMonth()
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .unpaid, "前提: 未払い")

        await viewModel.payCurrentMonth()

        XCTAssertEqual(mockAllowancePaymentRepository.payments.count, 1, "支払いが1件保存される")
        XCTAssertEqual(mockAllowancePaymentRepository.payments.first?.amount, 200, "金額は当月コイン合計")
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .paid, "再ロード後は支払い済み")
    }

    @MainActor
    func testPayCurrentMonthOnPartiallyPaidPaysOnlyRemainder() async {
        let cal = Calendar.current
        let thisMonth = cal.dateComponents([.year, .month], from: Date())

        let dishesId = UUID()
        mockHelpTaskRepository.tasks = [HelpTask(id: dishesId, name: "皿洗い", isActive: true, coinRate: 100)]
        var c1 = thisMonth; c1.day = 3; c1.hour = 12
        var c2 = thisMonth; c2.day = 5; c2.hour = 12
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c1)!),
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c2)!)
        ]
        // 既に 100 だけ支払い済み（期待 200 → 残額 100）
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: thisMonth.month!, year: thisMonth.year!, paidAt: Date())
        ]

        await viewModel.loadMonth()
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .partiallyPaid, "前提: 一部支払い済み")

        await viewModel.payCurrentMonth()

        let saved = mockAllowancePaymentRepository.payments
        XCTAssertEqual(saved.count, 2, "残額分の payment が1件だけ追加される（全額二重払いしない）")
        XCTAssertEqual(saved.last?.amount, 100, "追加額は残額(200-100)のみ")
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .paid, "完済後は支払い済み")
    }

    // CLAUDE.md: date-math 反復弱点(#112/#114/#115)への予防線。年境界(Dec→Jan)を必ず1件。
    // 「前年12月」を起点にすると次月=今年1月で必ず現在月以下 → future-guard を通過し実行日非依存。
    @MainActor
    func testGoToNextMonthCrossesYearBoundary() {
        let cal = Calendar.current
        let currentYear = cal.component(.year, from: Date())
        var decComps = DateComponents()
        decComps.year = currentYear - 1
        decComps.month = 12
        decComps.day = 1
        let december = cal.date(from: decComps)!

        let vm = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            initialMonth: december
        )

        vm.goToNextMonth()

        let comps = cal.dateComponents([.year, .month], from: vm.selectedMonth)
        XCTAssertEqual(comps.month, 1, "12月の次は1月")
        XCTAssertEqual(comps.year, currentYear, "前年12月 → 今年1月で年が繰り上がる (Dec→Jan)")
    }

    // MARK: - #125 M-1: 水平スワイプの方向（iOS 慣習に合わせる）

    // 起点を「前月」にし、左スワイプ→当月（== currentMonthStart で future-guard を通過）を期待。
    // 当月/前月の相対起点に限定することで実行日・年境界に依存しない（#112/#114/#115 の date-math 弱点予防）。
    @MainActor
    func testSwipeLeftAdvancesToNextMonth() {
        let cal = Calendar.current
        let currentStart = cal.date(from: cal.dateComponents([.year, .month], from: Date()))!
        let lastMonth = cal.date(byAdding: .month, value: -1, to: currentStart)!

        let vm = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            initialMonth: lastMonth
        )

        vm.handleHorizontalSwipe(translationWidth: -60)

        let comps = cal.dateComponents([.year, .month], from: vm.selectedMonth)
        let expected = cal.dateComponents([.year, .month], from: currentStart)
        XCTAssertEqual(comps.year, expected.year, "左スワイプ（width<0）は次の月（当月）へ進むべき")
        XCTAssertEqual(comps.month, expected.month, "左スワイプ（width<0）は次の月（当月）へ進むべき")
    }

    // 起点を「当月」にし、右スワイプ→前月を期待。buggy 方向だと goToNextMonth が future-guard で no-op になり当月のまま fail する。
    @MainActor
    func testSwipeRightGoesToPreviousMonth() {
        let cal = Calendar.current
        let currentStart = cal.date(from: cal.dateComponents([.year, .month], from: Date()))!

        let vm = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowancePaymentRepository: mockAllowancePaymentRepository,
            initialMonth: currentStart
        )

        vm.handleHorizontalSwipe(translationWidth: 60)

        let comps = cal.dateComponents([.year, .month], from: vm.selectedMonth)
        let expected = cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: -1, to: currentStart)!)
        XCTAssertEqual(comps.year, expected.year, "右スワイプ（width>0）は前の月へ戻るべき")
        XCTAssertEqual(comps.month, expected.month, "右スワイプ（width>0）は前の月へ戻るべき")
    }

    // MARK: - #125 M-2: 記録ゼロの月は ¥0 支払い CTA を出さない

    @MainActor
    func testEmptyMonthIsPaidSoNoCTA() async {
        mockHelpTaskRepository.tasks = []
        mockHelpRecordRepository.records = []
        mockAllowancePaymentRepository.payments = []

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.totalCoins, 0, "前提: 記録ゼロで獲得コインは 0")
        XCTAssertEqual(
            viewModel.snapshot?.paymentStatus, .paid,
            "獲得 0 の月は支払い対象なし → .paid（CTA 非表示）。空月で ¥0 CTA が出る回帰を防ぐ"
        )
    }

    // MARK: - #173 Finding 1: 取得失敗時の挙動

    /// 取得に失敗しても isLoading は必ず戻り、ローディング表示に貼り付かない。
    ///
    /// #173 で追加した `DebugLogger.error` は静的メソッドで差し替え口が無いため
    /// 「ログが出たこと」自体は assert していない（同ファイル :119 の
    /// `payCurrentMonth` の catch も同じ流儀）。ここで固定するのは、
    /// 未テストのまま放置されていた catch 経路の観測可能な挙動。
    @MainActor
    func testLoadMonthFailureClearsLoadingAndSnapshot() async {
        mockHelpRecordRepository.shouldThrowError = true

        await viewModel.loadMonth()

        XCTAssertFalse(viewModel.isLoading, "取得失敗後も isLoading が true のままだと画面がスピナーで固まる")
        XCTAssertNil(viewModel.snapshot, "取得失敗時は snapshot を持たない")
    }

    /// 失敗は直前の成功結果を残さない。
    ///
    /// snapshot を残すと「新しい月のラベル + 前の月の数字」という
    /// 取り違えを起こすため、意図的に破棄する挙動を固定する。
    @MainActor
    func testLoadMonthFailureDiscardsPreviouslyLoadedSnapshot() async {
        mockHelpTaskRepository.tasks = []
        mockHelpRecordRepository.records = []
        mockAllowancePaymentRepository.payments = []
        await viewModel.loadMonth()
        XCTAssertNotNil(viewModel.snapshot, "前提: 一度は取得に成功している")

        mockHelpRecordRepository.shouldThrowError = true
        await viewModel.loadMonth()

        XCTAssertNil(viewModel.snapshot, "失敗時に前回の snapshot が残ると月と数字が食い違う")
    }

    // MARK: - #279 おまけ付きの支払い

    /// testPayCurrentMonthSavesPaymentAndMarksPaid と同じ準備: 今月の固定日（3 日・5 日）に皿洗い 100 × 2 回 = 200。
    /// 支払いは空。今月の年月の components を返す。
    @MainActor
    @discardableResult
    private func seedTwoDishesThisMonth() -> DateComponents {
        let cal = Calendar.current
        let thisMonth = cal.dateComponents([.year, .month], from: Date())

        let dishesId = UUID()
        mockHelpTaskRepository.tasks = [HelpTask(id: dishesId, name: "皿洗い", isActive: true, coinRate: 100)]

        var c1 = thisMonth; c1.day = 3; c1.hour = 12
        var c2 = thisMonth; c2.day = 5; c2.hour = 12
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c1)!),
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishesId, recordedAt: cal.date(from: c2)!)
        ]
        mockAllowancePaymentRepository.payments = []
        return thisMonth
    }

    /// 今月の指定日の 12 時（fixture 用の固定日）。
    private func dateInThisMonth(day: Int) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month], from: Date())
        comps.day = day
        comps.hour = 12
        return cal.date(from: comps)!
    }

    private var effortBonus: PaymentBonus { PaymentBonus(amount: 50, stamp: .effort)! }

    @MainActor
    func testPayWithBonusSavesBonusOnSameRow() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .unpaid, "前提: 未払い")

        await viewModel.payCurrentMonth(bonus: effortBonus)

        XCTAssertEqual(mockAllowancePaymentRepository.payments.count, 1, "おまけは別の行にせず、支払いと同じ 1 行に載せる")
        XCTAssertEqual(mockAllowancePaymentRepository.payments.first?.amount, 200, "amount は稼ぎのまま")
        XCTAssertEqual(mockAllowancePaymentRepository.payments.first?.bonusAmount, 50)
        XCTAssertEqual(mockAllowancePaymentRepository.payments.first?.bonusStampKey, "effort", "保存するのは表示文言ではなくキー")
    }

    @MainActor
    func testPayWithBonusKeepsPaidAmountAsEarnings() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()

        await viewModel.payCurrentMonth(bonus: effortBonus)

        XCTAssertEqual(viewModel.snapshot?.paidAmount, 200, "おまけを払った額に混ぜない")
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .paid)
    }

    /// おまけが paymentStatus に漏れないことを見る。稼ぎ 200 に対し amount 100 + おまけ 100 の行を 1 つ置く。
    /// 漏れていれば 200 になって .paid になるので、.partiallyPaid で検出できる。
    @MainActor
    func testBonusDoesNotCountTowardPaymentStatus() async {
        let thisMonth = seedTwoDishesThisMonth()
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: dateInThisMonth(day: 15), bonusAmount: 100, bonusStampKey: "effort")
        ]

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .partiallyPaid, "おまけは払った額に数えない")
        XCTAssertEqual(viewModel.snapshot?.paidAmount, 100)
    }

    @MainActor
    func testPayWithBonusSetsCelebration() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()

        await viewModel.payCurrentMonth(bonus: effortBonus)

        XCTAssertEqual(viewModel.celebratingBonus, effortBonus, "おまけ付きで払えたら演出を出す")
    }

    @MainActor
    func testPlainPayDoesNotSetCelebration() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()

        await viewModel.payCurrentMonth()

        XCTAssertEqual(mockAllowancePaymentRepository.payments.count, 1, "前提: 支払いは保存されている")
        XCTAssertNil(viewModel.celebratingBonus, "おまけなしの支払いは今と同じで、演出を出さない")
    }

    @MainActor
    func testDismissCelebrationClears() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()
        await viewModel.payCurrentMonth(bonus: effortBonus)
        XCTAssertNotNil(viewModel.celebratingBonus, "前提: 演出中")

        viewModel.dismissCelebration()

        XCTAssertNil(viewModel.celebratingBonus)
    }

    @MainActor
    func testPayPostsAllowancePaymentUpdated() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()
        let posted = expectation(forNotification: .allowancePaymentUpdated, object: nil)

        await viewModel.payCurrentMonth()

        await fulfillment(of: [posted], timeout: 1.0)
    }

    @MainActor
    func testFailedPayDoesNotPostAllowancePaymentUpdated() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()
        mockAllowancePaymentRepository.shouldThrowError = true
        let posted = expectation(forNotification: .allowancePaymentUpdated, object: nil)
        posted.isInverted = true

        await viewModel.payCurrentMonth()

        // 通知は payCurrentMonth の中で同期的に出るので、戻った時点で出ていなければ出ない
        await fulfillment(of: [posted], timeout: 0.1)
    }

    @MainActor
    func testPayWithBonusFailureDoesNotCelebrate() async {
        seedTwoDishesThisMonth()
        await viewModel.loadMonth()
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .unpaid, "前提: 未払いで、保存まで進む状態")
        // loadMonth の後に失敗を仕込む（先に仕込むと loadMonth が失敗し、保存まで進まずに空振りで通ってしまう）
        mockAllowancePaymentRepository.shouldThrowError = true

        await viewModel.payCurrentMonth(bonus: effortBonus)

        XCTAssertNil(viewModel.celebratingBonus, "保存に失敗したら演出を出さない")
        XCTAssertTrue(mockAllowancePaymentRepository.payments.isEmpty)
    }

    @MainActor
    func testPayWithBonusOnPaidMonthIsNoOp() async {
        let thisMonth = seedTwoDishesThisMonth()
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 200, month: thisMonth.month!, year: thisMonth.year!, paidAt: dateInThisMonth(day: 15))
        ]
        await viewModel.loadMonth()
        XCTAssertEqual(viewModel.snapshot?.paymentStatus, .paid, "前提: 支払い済み")

        await viewModel.payCurrentMonth(bonus: effortBonus)

        XCTAssertEqual(mockAllowancePaymentRepository.payments.count, 1, "支払い済みの月には何も保存しない")
        XCTAssertNil(viewModel.celebratingBonus)
    }

    @MainActor
    func testLoadMonthListsBonusesOfSelectedMonthOnly() async {
        let cal = Calendar.current
        let thisMonth15 = dateInThisMonth(day: 15)
        let thisMonth = cal.dateComponents([.year, .month], from: thisMonth15)
        // 年境界でも正しく前の月になるよう、月の足し引きで先月を作る
        let lastMonth15 = cal.date(byAdding: .month, value: -1, to: thisMonth15)!
        let lastMonth = cal.dateComponents([.year, .month], from: lastMonth15)

        mockHelpTaskRepository.tasks = []
        mockHelpRecordRepository.records = []
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: thisMonth15, bonusAmount: 50, bonusStampKey: "effort"),
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: thisMonth15),
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: lastMonth.month!, year: lastMonth.year!,
                             paidAt: lastMonth15, bonusAmount: 30, bonusStampKey: "thanks")
        ]

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.bonuses.map(\.amount), [50], "表示中の月の、おまけのある行だけを並べる")
        XCTAssertEqual(viewModel.snapshot?.bonuses.first?.stamp, .effort)
    }

    @MainActor
    func testBonusesAreSortedByPaidAtAscending() async {
        let cal = Calendar.current
        let thisMonth = cal.dateComponents([.year, .month], from: dateInThisMonth(day: 15))

        mockHelpTaskRepository.tasks = []
        mockHelpRecordRepository.records = []
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 0, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: dateInThisMonth(day: 20), bonusAmount: 30, bonusStampKey: "thanks"),
            AllowancePayment(id: UUID(), childId: child.id, amount: 0, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: dateInThisMonth(day: 10), bonusAmount: 10, bonusStampKey: "steady")
        ]

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.bonuses.map(\.amount), [10, 30], "支払った日の古い順")
    }

    @MainActor
    func testUnknownStampKeyIsListedWithFallback() async {
        let cal = Calendar.current
        let thisMonth = cal.dateComponents([.year, .month], from: dateInThisMonth(day: 15))

        mockHelpTaskRepository.tasks = []
        mockHelpRecordRepository.records = []
        mockAllowancePaymentRepository.payments = [
            AllowancePayment(id: UUID(), childId: child.id, amount: 100, month: thisMonth.month!, year: thisMonth.year!,
                             paidAt: dateInThisMonth(day: 15), bonusAmount: 40, bonusStampKey: "gold")
        ]

        await viewModel.loadMonth()

        let entries = viewModel.snapshot?.bonuses ?? []
        XCTAssertEqual(entries.count, 1, "未知のキーでも、おまけは捨てずに並べる")
        XCTAssertNil(entries.first?.stamp)
        XCTAssertEqual(entries.first?.emoji, "🎁")
        XCTAssertEqual(entries.first?.title, BonusStamp.fallbackTitle)
    }

    // MARK: - 月ラベルの i18n (#155 コメント報告分)

    /// ja では現行表記「2026年7月」と同一であること (非退行)。
    func testMonthLabelJapaneseLocaleKeepsCurrentStyle() {
        let label = MonthlySummaryViewModel.monthLabel(
            year: 2026, month: 7, locale: Locale(identifier: "ja_JP")
        )
        XCTAssertEqual(label, "2026年7月", "rendered: \(label)")
    }

    /// en では日本語ハードコードではなく「July 2026」相当になること。
    func testMonthLabelEnglishLocaleUsesLocalizedTemplate() {
        let label = MonthlySummaryViewModel.monthLabel(
            year: 2026, month: 7, locale: Locale(identifier: "en_US")
        )
        XCTAssertEqual(label, "July 2026", "rendered: \(label)")
        XCTAssertFalse(label.contains("年"), "en locale に日本語表記が混入: \(label)")
    }

    // MARK: - 記録した時の単価 (#310)

    @MainActor
    func testBreakdownAndTotalUseRecordRate() async {
        let cal = Calendar.current
        var components = cal.dateComponents([.year, .month], from: Date())
        components.day = 1
        components.hour = 12
        let recordedAt = cal.date(from: components)!
        let dishes = HelpTask(id: UUID(), name: "皿洗い", isActive: true, coinRate: 100)
        mockHelpTaskRepository.tasks = [dishes]
        mockHelpRecordRepository.records = [
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishes.id, recordedAt: recordedAt, coinRate: 10),
            HelpRecord(id: UUID(), childId: child.id, helpTaskId: dishes.id, recordedAt: recordedAt)
        ]

        await viewModel.loadMonth()

        XCTAssertEqual(viewModel.snapshot?.totalCoins, 110)
        XCTAssertEqual(viewModel.snapshot?.taskBreakdown.first?.coinTotal, 110, "内訳の合計も月の合計とそろう")
    }
}
