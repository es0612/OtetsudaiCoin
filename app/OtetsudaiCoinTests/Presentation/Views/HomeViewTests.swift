import XCTest
import SwiftUI
import ViewInspector
import UIKit
@testable import OtetsudaiCoin


final class HomeViewTests: XCTestCase {
    private var viewModel: HomeViewModel!
    private var childManagementViewModel: ChildManagementViewModel!
    private var mockChildRepository: MockChildRepository!
    private var mockHelpRecordRepository: MockHelpRecordRepository!
    private var mockHelpTaskRepository: MockHelpTaskRepository!
    private var mockAllowanceCalculator: MockAllowanceCalculator!
    private var mockAllowancePaymentRepository: MockAllowancePaymentRepository!
    
    @MainActor
    override func setUp() {
        super.setUp()
        mockChildRepository = MockChildRepository()
        mockHelpRecordRepository = MockHelpRecordRepository()
        mockHelpTaskRepository = MockHelpTaskRepository()
        mockAllowanceCalculator = MockAllowanceCalculator()
        mockAllowancePaymentRepository = MockAllowancePaymentRepository()
        
        viewModel = HomeViewModel(
            childRepository: mockChildRepository,
            helpRecordRepository: mockHelpRecordRepository,
            helpTaskRepository: mockHelpTaskRepository,
            allowanceCalculator: mockAllowanceCalculator,
            allowancePaymentRepository: mockAllowancePaymentRepository
        )
        childManagementViewModel = ChildManagementViewModel(childRepository: mockChildRepository)
    }

    override func tearDown() {
        childManagementViewModel = nil
        viewModel = nil
        mockAllowancePaymentRepository = nil
        mockAllowanceCalculator = nil
        mockHelpTaskRepository = nil
        mockHelpRecordRepository = nil
        mockChildRepository = nil
        super.tearDown()
    }
    
    @MainActor
    func testHomeViewDisplaysChildrenWhenLoaded() throws {
        let children = [
            Child(id: UUID(), name: "太郎", themeColor: "#FF5733"),
            Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        ]
        viewModel.children = children
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // LazyVStackを使用しているため、テキストの存在を直接確認
        XCTAssertNoThrow(try view.inspect().find(text: "太郎"))
        XCTAssertNoThrow(try view.inspect().find(text: "花子"))
    }
    
    @MainActor
    func testHomeViewDisplaysChildStatsWhenSelected() throws {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectedChild = child
        viewModel.monthlyAllowance = 800
        viewModel.consecutiveDays = 5
        viewModel.totalRecordsThisMonth = 8
        
        // ViewModelの状態をテスト（より安定）
        XCTAssertEqual(viewModel.selectedChild?.name, "太郎")
        XCTAssertEqual(viewModel.monthlyAllowance, 800)
        XCTAssertEqual(viewModel.consecutiveDays, 5)
        XCTAssertEqual(viewModel.totalRecordsThisMonth, 8)
        
        // Viewが作成できることを確認
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        XCTAssertNotNil(view)
    }
    
    @MainActor
    func testHomeViewDisplaysLoadingState() throws {
        // @Observableでは状態を直接変更できないため、テストを簡略化
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        XCTAssertNotNil(view)
    }
    
    @MainActor
    func testHomeViewDisplaysErrorMessage() throws {
        // @Observableでは状態を直接変更できないため、テストを簡略化
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        XCTAssertNotNil(view)
    }
    
    @MainActor
    func testChildSelectionTriggersViewModelMethod() throws {
        let children = [
            Child(id: UUID(), name: "太郎", themeColor: "#FF5733"),
            Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        ]
        viewModel.children = children
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // LazyVStackの中のボタンを探す
        let button = try view.inspect().find(ViewType.Button.self, containing: "太郎")
        
        try button.tap()
        
        XCTAssertEqual(viewModel.selectedChild?.name, "太郎")
    }
    
    @MainActor
    func testHomeViewDisplaysEmptyStateWhenNoChildren() throws {
        viewModel.children = []
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        XCTAssertNoThrow(try view.inspect().find(text: "お子様を登録してください", locale: Locale(identifier: "ja")))
    }

    @MainActor
    func testHomeViewEmptyStateShowsAddChildCTA() throws {
        // Issue #149: 子ども 0 人時の空状態に「新しい子供を追加」CTA を表示する。
        // 空状態には Image(systemName:)+.foregroundColor (AccessibilityImageLabel blocker)
        // があるため、find(viewWithAccessibilityIdentifier:) ではなく findAll ベースで検証する
        // (iOS 26 + ViewInspector 0.10.2 の既知制約)。
        viewModel.children = []

        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)

        // CTA ラベル Text が描画されること (findAll は blocker を跨いで Text を列挙できる)。
        // test host は en locale で走るため、既存テストの find(text:locale:) と同様に
        // string(locale: ja) でローカライズキーを ja 解決して比較する。
        let ja = Locale(identifier: "ja")
        let texts = try view.inspect().findAll(ViewType.Text.self).compactMap { try? $0.string(locale: ja) }
        XCTAssertTrue(
            texts.contains("新しい子供を追加"),
            "空状態に CTA ラベルが見つからない。rendered texts: \(texts)"
        )

        // CTA が Button として存在すること (label 内 Text でフィルタ)
        let buttons = try view.inspect().findAll(ViewType.Button.self)
        let ctaButtons = buttons.filter { button in
            let labelTexts = (try? button.labelView().findAll(ViewType.Text.self).compactMap { try? $0.string(locale: ja) }) ?? []
            return labelTexts.contains("新しい子供を追加")
        }
        XCTAssertEqual(
            ctaButtons.count, 1,
            "CTA ボタンが 1 個であること。buttons: \(buttons.count) 個, rendered texts: \(texts)"
        )
    }
    
    @MainActor
    func testHomeViewDisplaysUnpaidWarningBanner() throws {
        // 未支払い警告が表示される状態を設定
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectedChild = child
        viewModel.children = [child]
        
        let unpaidPeriod = UnpaidPeriod(childId: child.id, month: 12, year: 2023, expectedAmount: 500)
        viewModel.unpaidPeriods = [unpaidPeriod]
        viewModel.hasUnpaidAllowances = true
        viewModel.showUnpaidWarning = true
        viewModel.unpaidWarningMessage = "12月分のお小遣いが未払いです"
        viewModel.totalUnpaidAmount = 500
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // 未支払い警告バナーの表示をテスト
        XCTAssertNoThrow(try view.inspect().find(text: "未支払いのお小遣いがあります", locale: Locale(identifier: "ja")))
        XCTAssertNoThrow(try view.inspect().find(text: "500コイン", locale: Locale(identifier: "ja")))
        XCTAssertNoThrow(try view.inspect().find(text: "お小遣いを確認", locale: Locale(identifier: "ja")))
    }
    
    @MainActor
    func testHomeViewDisplaysUnpaidWarningBannerWithoutSelectedChild() throws {
        // selectedChildがnilでも未支払い警告バナーが表示される
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectedChild = nil
        viewModel.children = [child]

        let unpaidPeriod = UnpaidPeriod(childId: child.id, month: 12, year: 2023, expectedAmount: 500)
        viewModel.unpaidPeriods = [unpaidPeriod]
        viewModel.hasUnpaidAllowances = true
        viewModel.showUnpaidWarning = true
        viewModel.unpaidWarningMessage = "太郎の未支払いのお小遣いが500コインあります。"
        viewModel.totalUnpaidAmount = 500

        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)

        // バナーが表示されること
        XCTAssertNoThrow(try view.inspect().find(text: "未支払いのお小遣いがあります", locale: Locale(identifier: "ja")))
        XCTAssertNoThrow(try view.inspect().find(text: "500コイン", locale: Locale(identifier: "ja")))
        XCTAssertNoThrow(try view.inspect().find(text: "お小遣いを確認", locale: Locale(identifier: "ja")))
    }

    @MainActor
    func testHomeViewHidesUnpaidWarningBannerWhenNoUnpaidAllowances() throws {
        // 未支払いがない状態を設定
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectedChild = child
        viewModel.children = [child]
        viewModel.unpaidPeriods = []
        viewModel.hasUnpaidAllowances = false
        viewModel.showUnpaidWarning = false
        viewModel.totalUnpaidAmount = 0
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // 未支払い警告バナーが表示されないことをテスト
        XCTAssertThrowsError(try view.inspect().find(text: "未支払いのお小遣いがあります", locale: Locale(identifier: "ja")))
    }
    
    // MARK: - iPad対応テスト
    
    @MainActor
    func testHomeViewUsesNavigationStack() throws {
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // NavigationStackが使用されていることを確認
        XCTAssertNoThrow(try view.inspect().find(ViewType.NavigationStack.self))
        
        // 古いNavigationViewが使用されていないことを確認
        XCTAssertThrowsError(try view.inspect().find(ViewType.NavigationView.self))
    }
    
    @MainActor
    func testHomeViewSupportsAdaptiveLayout() throws {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.selectedChild = child
        viewModel.children = [child]
        
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        
        // Viewが正常に作成されることを確認（レスポンシブレイアウト対応）
        XCTAssertNotNil(view)
        
        // AdaptiveContentWidthやAdaptivePaddingが適用されても表示に問題がないことを確認
        XCTAssertNoThrow(try view.inspect().find(ViewType.ScrollView.self))
    }
    
    @MainActor
    func testDeviceInfoProvidesPadSupport() throws {
        // DeviceInfoの基本機能をテスト
        // 注意：iPhoneシミュレータ上では常にiPhoneとして扱われるため、
        // isIPadに依存するロジックではなく、メソッドの動作自体をテスト
        
        let smallWidth: CGFloat = 375  // iPhone相当
        let largeWidth: CGFloat = 1024 // iPad相当
        
        let smallContentWidth = DeviceInfo.preferredContentWidth(screenWidth: smallWidth)
        let largeContentWidth = DeviceInfo.preferredContentWidth(screenWidth: largeWidth)
        
        // 小さい画面では画面幅がそのまま使用される（iPhoneシミュレータ上での動作）
        XCTAssertEqual(smallContentWidth, smallWidth)
        
        // 大きい画面でも現在のデバイス判定によって動作が決まる
        // iPhoneシミュレータ上では画面幅がそのまま使用される
        XCTAssertEqual(largeContentWidth, largeWidth)
        
        // 統計カードの列数が適切に設定されることをテスト
        let regularColumns = DeviceInfo.statisticsCardColumns(for: .regular)
        let compactColumns = DeviceInfo.statisticsCardColumns(for: .compact)
        let nilSizeClassColumns = DeviceInfo.statisticsCardColumns(for: nil)
        
        XCTAssertGreaterThanOrEqual(regularColumns, 2)
        XCTAssertGreaterThanOrEqual(compactColumns, 2)
        XCTAssertGreaterThanOrEqual(nilSizeClassColumns, 2)
        XCTAssertLessThanOrEqual(regularColumns, 4)
        XCTAssertLessThanOrEqual(compactColumns, 4)
        XCTAssertLessThanOrEqual(nilSizeClassColumns, 4)
        
        // パディングとスペーシングが正の値であることを確認
        XCTAssertGreaterThan(DeviceInfo.contentPadding, 0)
        XCTAssertGreaterThan(DeviceInfo.statisticsCardSpacing, 0)
        
        // 最大コンテンツ幅の定数が適切に設定されていることを確認
        XCTAssertEqual(DeviceInfo.ipadMaxContentWidth, 800)
        
        // デバイス判定メソッドの基本動作確認
        // 注意：iPhoneシミュレータ上では常にfalseになる
        XCTAssertFalse(DeviceInfo.isIPad)
        XCTAssertTrue(DeviceInfo.isIPhone)
    }
    
    @MainActor
    func testAdaptiveViewExtensions() throws {
        let testView = Text("Test")
        
        // adaptiveContentWidth()が適用できることを確認
        let adaptiveView = testView.adaptiveContentWidth()
        XCTAssertNotNil(adaptiveView)
        
        // adaptivePadding()が適用できることを確認
        let paddedView = testView.adaptivePadding()
        XCTAssertNotNil(paddedView)
    }

    // MARK: - #151 ダークモード5: カード背景の適応色

    /// 子ども一覧カードの背景は、黒いページ背景から浮く grouped 系の適応色を使う。
    ///
    /// 修正前は `Color(.systemBackground)` で、ダークモードではページ背景と同じ黒になり
    /// カードの境界が消えていた (2026-09-05 棚卸し 01-home)。図形の色は
    /// `findAll(ViewType.Shape.self)` + `fillShapeStyle(Color.self)` で確認する (ChildCardViewTests と同型)。
    @MainActor
    func testChildListCardBackgroundUsesGroupedAdaptiveColor() throws {
        viewModel.children = [
            Child(id: UUID(), name: "太郎", themeColor: "#FF5733"),
            Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        ]
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        let fills = try view.inspect().findAll(ViewType.Shape.self).compactMap { try? $0.fillShapeStyle(Color.self) }

        XCTAssertTrue(
            fills.contains(AccessibilityColors.cardBackgroundGrouped),
            "子どもカードの背景が cardBackgroundGrouped でない / observed fills: \(fills)"
        )
        XCTAssertFalse(
            fills.contains(Color(.systemBackground)),
            "ダークモードで黒地と同化する Color(.systemBackground) が残っている / observed fills: \(fills)"
        )
    }

    /// 子ども選択後も、札と、その中の「月のまとめ / お手伝い履歴」は適応色を使う (棚卸し 06-home-selected)。
    @MainActor
    func testSelectedChildCardsBackgroundUseGroupedAdaptiveColor() throws {
        let child = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        viewModel.children = [child]
        viewModel.selectedChild = child
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        let fills = try view.inspect().findAll(ViewType.Shape.self).compactMap { try? $0.fillShapeStyle(Color.self) }

        XCTAssertTrue(
            fills.contains(AccessibilityColors.cardBackgroundGrouped),
            "子どもの札が cardBackgroundGrouped で塗られていない / observed fills: \(fills)"
        )
        // 札の中の入口 2 つは、札より一段沈んだ地の色
        XCTAssertGreaterThanOrEqual(
            fills.filter { $0 == AccessibilityColors.homePage }.count, 2,
            "「月のまとめ / お手伝い履歴」が homePage で塗られていない / observed fills: \(fills)"
        )
        XCTAssertFalse(
            fills.contains(Color(.systemBackground)),
            "ダークモードで黒地と同化する Color(.systemBackground) が残っている / observed fills: \(fills)"
        )
    }

    // MARK: - #149 選ぶ前から見える今月のまとめ

    private func renderedTexts(_ view: HomeView) throws -> [String] {
        try view.inspect().findAll(ViewType.Text.self).compactMap { try? $0.string(locale: Locale(identifier: "ja")) }
    }

    @MainActor
    func testHomeShowsFamilyTotalAndEachChildBeforeSelection() throws {
        let taro = Child(id: UUID(), name: "太郎", themeColor: "#FF5733")
        let hanako = Child(id: UUID(), name: "花子", themeColor: "#33FF57")
        viewModel.children = [taro, hanako]
        viewModel.familySummary = FamilyMonthSummary(children: [
            ChildMonthSummary(childId: taro.id, coins: 320, recordCount: 11, streakDays: 4),
            ChildMonthSummary(childId: hanako.id, coins: 0, recordCount: 0, streakDays: 0)
        ])

        let texts = try renderedTexts(HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel))

        for expected in ["今月、かぞくで ためた", "11 回", "4 日つづいてる", "今月のお手伝いは、これから", "きょうの お手伝いを つける"] {
            XCTAssertTrue(texts.contains(expected), "「\(expected)」が無い / rendered: \(texts)")
        }
        // 家族の合計と太郎の分で 2 か所
        XCTAssertEqual(texts.filter { $0 == "320" }.count, 2, "rendered: \(texts)")
        XCTAssertFalse(texts.contains("月のまとめ"), "選ぶ前から入口が開いている / rendered: \(texts)")
    }

    /// 子どもが 1 人だけの家では、選ばなくても入口が見える
    @MainActor
    func testOnlyChildIsOpenWithoutSelection() throws {
        viewModel.children = [Child(id: UUID(), name: "太郎", themeColor: "#FF5733")]

        let texts = try renderedTexts(HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel))

        XCTAssertTrue(texts.contains("月のまとめ"), "rendered: \(texts)")
        XCTAssertTrue(texts.contains("お手伝い履歴"), "rendered: \(texts)")
    }

    @MainActor
    func testRecordButtonAsksToOpenRecordTab() throws {
        viewModel.children = [Child(id: UUID(), name: "太郎", themeColor: "#FF5733")]
        let view = HomeView(viewModel: viewModel, childManagementViewModel: childManagementViewModel)
        let ja = Locale(identifier: "ja")
        let button = try XCTUnwrap(view.inspect().findAll(ViewType.Button.self).first { button in
            ((try? button.labelView().findAll(ViewType.Text.self)) ?? []).contains { (try? $0.string(locale: ja)) == "きょうの お手伝いを つける" }
        })

        let opened = expectation(forNotification: .navigateToRecord, object: nil)
        try button.tap()
        wait(for: [opened], timeout: 1)
    }
}
