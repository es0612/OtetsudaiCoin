import SwiftUI
import UIKit

struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    // 子ども 0 人時の空状態 CTA から ChildFormView を開くための pass-through (Issue #149)
    let childManagementViewModel: ChildManagementViewModel
    @State private var showingAddChildForm = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 読み直しのたびに画面を差し替えると、瓶のコインが毎回消えるので、最初の 1 回だけ待つ形を出す
                if viewModel.isLoading && viewModel.children.isEmpty {
                    SkeletonViews.HomeViewSkeleton()
                } else if let errorMessage = viewModel.errorMessage {
                    VStack {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(AccessibilityColors.errorRed)
                        Text(errorMessage)
                            .appFont(.errorMessage)
                            .foregroundColor(AccessibilityColors.errorRed)
                            .multilineTextAlignment(.center)
                            .padding()
                        Button("再試行") {
                            viewModel.loadChildren()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.children.isEmpty {
                    VStack(spacing: AppSpacing.xxl) {
                        // まだ空の瓶
                        CoinJarView(coinCount: 0, outline: AccessibilityColors.homeAccentText)
                        Text("お子様を登録してください")
                            .font(.system(.title2, design: .rounded).weight(.heavy))
                            .foregroundColor(AccessibilityColors.homeInk)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                        // Issue #149: 空状態から直接子ども登録へ進める CTA
                        // (履歴画面の空状態 CTA と同じ .primaryButton() パターン)
                        Button(action: {
                            showingAddChildForm = true
                        }) {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text("新しい子供を追加")
                            }
                        }
                        .primaryButton()
                        .accessibilityIdentifier("home_empty_add_child_button")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: AppSpacing.lg) {
                                HomeHeaderView(totalCoins: viewModel.familySummary.totalCoins) {
                                    NotificationCenter.default.post(name: .navigateToRecord, object: nil)
                                }

                                VStack(spacing: AppSpacing.lg) {
                                    // 未支払い警告バナー
                                    if viewModel.showUnpaidWarning {
                                        unpaidWarningBanner
                                    }

                                    childrenListView(scrollTo: { scrollToOpenCard(of: $0, with: proxy) })
                                }
                                .padding(.horizontal, DeviceInfo.contentPadding)
                                .padding(.bottom, AppSpacing.xxl)
                                .frame(maxWidth: DeviceInfo.ipadMaxContentWidth)
                                .frame(maxWidth: .infinity)
                                .background(AccessibilityColors.homePage)
                            }
                            .background(AccessibilityColors.homePage)
                        }
                    }
                    // 時計の後ろと、下に引っぱったときの上の余白も、帯の色でつなげる
                    .background(alignment: .top) {
                        AccessibilityColors.homeBand
                            .frame(height: 240)
                            .ignoresSafeArea(edges: .top)
                    }
                    // スクロールした札が、時計と重なって見えないようにする
                    .overlay(alignment: .top) {
                        AccessibilityColors.homeBand
                            .ignoresSafeArea(edges: .top)
                            .frame(height: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AccessibilityColors.homePage.ignoresSafeArea())
            // 題名は上の帯に代えた。開いた先の「戻る」の名前にだけ使う
            .navigationTitle("おてつだいコイン")
            .toolbar(.hidden, for: .navigationBar)
            .task {
                // #44: 初期ロードを View 側の `.task` に統一（履歴系画面と同じパターン）。
                // `.onAppear` から fire-and-forget の Task 起動だと、NotificationManager 経由の
                // 自動再ロードと競合してメイン画面が空表示のまま固定されるケースが残っていた。
                await viewModel.loadChildrenAsync()
            }
        }
        .sheet(isPresented: $showingAddChildForm) {
            // SettingsView の追加フローと同じ形 (ChildFormView + editingChild: nil)
            ChildFormView(viewModel: childManagementViewModel, editingChild: nil)
        }
        .alert("エラー", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") {
                viewModel.clearMessages()
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .alert("完了", isPresented: .constant(viewModel.successMessage != nil)) {
            Button("OK") {
                viewModel.clearMessages()
            }
        } message: {
            Text(viewModel.successMessage ?? "")
        }
    }

    /// 子どもが 1 人だけなら、選ばなくても開いておく
    private func isOpen(_ child: Child) -> Bool {
        viewModel.selectedChild?.id == child.id || viewModel.children.count == 1
    }

    /// 開いた札の 2 つのボタンが下のタブに隠れるときだけ、見える所まで送る。
    /// 大きい文字やお知らせがあるときに起きる。札の下の端まで見えていれば動かない
    private func scrollToOpenCard(of child: Child, with proxy: ScrollViewProxy) {
        Task { @MainActor in
            // 札が開いた後の高さで位置を決めるため、開く動きが終わるのを待つ
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 320))
            guard viewModel.selectedChild?.id == child.id else { return }
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
                proxy.scrollTo(child.id)
            }
        }
    }

    private func childrenListView(scrollTo: @escaping (Child) -> Void) -> some View {
        // iPad の広い画面では 2 列に並ぶ
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 300), spacing: AppSpacing.lg, alignment: .top)],
            spacing: AppSpacing.lg
        ) {
            ForEach(viewModel.children, id: \.id) { child in
                HomeChildCard(
                    child: child,
                    summary: viewModel.familySummary.summary(for: child.id),
                    isOpen: isOpen(child),
                    onSelect: {
                        viewModel.selectChild(child)
                        scrollTo(child)
                    },
                    entries: { entries(for: child) }
                )
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: viewModel.selectedChild?.id)
    }

    /// 選んだ子の、月のまとめとお手伝い履歴への入口
    @ViewBuilder private func entries(for child: Child) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 10) { entryLinks(for: child) }
        } else {
            HStack(spacing: 10) { entryLinks(for: child) }
        }
    }

    @ViewBuilder private func entryLinks(for child: Child) -> some View {
        NavigationLink(destination: monthlySummaryView(for: child)) {
            HomeEntryLabel(icon: "chart.bar.fill", title: "月のまとめ")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home_monthly_summary_entry")

        NavigationLink(destination: getHelpHistoryView(for: child)) {
            HomeEntryLabel(icon: "list.clipboard.fill", title: "お手伝い履歴")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home_help_history_entry")
    }
    
    private func getHelpHistoryView(for child: Child) -> some View {
        let context = PersistenceController.shared.container.viewContext
        let repositoryFactory = RepositoryFactory(context: context)
        let viewModelFactory = ViewModelFactory(repositoryFactory: repositoryFactory)
        let historyViewModel = viewModelFactory.createHelpHistoryViewModel()
        
        return HelpHistoryView(viewModel: historyViewModel)
            .onAppear {
                historyViewModel.selectChild(child)
            }
    }
    
    private func monthlySummaryView(for child: Child, initialMonth: Date? = nil) -> some View {
        let context = PersistenceController.shared.container.viewContext
        let repositoryFactory = RepositoryFactory(context: context)
        let vm = MonthlySummaryViewModel(
            child: child,
            helpRecordRepository: repositoryFactory.createHelpRecordRepository(),
            helpTaskRepository: repositoryFactory.createHelpTaskRepository(),
            allowancePaymentRepository: repositoryFactory.createAllowancePaymentRepository(),
            initialMonth: initialMonth
        )
        return MonthlySummaryView(viewModel: vm)
            .onAppear { Task { await vm.loadMonth() } }
    }

    /// 大きい文字では、横に並べると 1 行 2〜3 文字の細い列になるので、縦に積む
    private var stacksBanner: Bool { typeSize >= .xxLarge }

    private var unpaidWarningBanner: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            if stacksBanner {
                unpaidTitle
                unpaidAmount
            } else {
                HStack(alignment: .firstTextBaseline) {
                    unpaidTitle
                    Spacer(minLength: AppSpacing.sm)
                    unpaidAmount
                }
            }

            if stacksBanner {
                unpaidPeriod
                unpaidLink
            } else {
                HStack {
                    unpaidPeriod
                    Spacer(minLength: AppSpacing.sm)
                    unpaidLink.layoutPriority(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.xLarge)
                .fill(AccessibilityColors.cardBackgroundGrouped)
                .appShadow(AppShadow.cardElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.xLarge)
                .stroke(AccessibilityColors.homeAccentText.opacity(0.35), lineWidth: 1)
        )
        // 検証撮影がバナーの出現を待つための id (Issue #309)。AX サイズではバナーだけで
        // 画面が埋まり、下の「お小遣いを確認」も子どものカードも画面外になる。
        // `.contain` を先に付け、中のリンクの id (home_unpaid_summary_link) を上書きしない。
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home_unpaid_banner")
    }

    private var unpaidTitle: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            // 最大の文字では、題名の幅を広く取る
            if !typeSize.isAccessibilitySize {
                Image(systemName: "bell.badge.fill")
                    .foregroundColor(AccessibilityColors.homeAccentText)
            }
            Text("未支払いのお小遣いがあります")
                .foregroundColor(AccessibilityColors.homeInk)
                .fontWeight(.semibold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
    }

    private var unpaidAmount: some View {
        Text("\(viewModel.totalUnpaidAmount)コイン")
            .font(.headline)
            .fontWeight(.bold)
            .foregroundColor(AccessibilityColors.homeAccentText)
    }

    @ViewBuilder private var unpaidPeriod: some View {
        if !viewModel.unpaidPeriods.isEmpty {
            // 誰の、いつの分か。払い方はとなりのボタンで分かるので、文では書かない
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.unpaidChildNamesText())
                    .foregroundColor(AccessibilityColors.homeInk)
                    .fontWeight(.medium)
                // 「2026年」と「11月」の間で折れないように、つなぐ文字をはさむ
                Text(viewModel.unpaidPeriodsText().replacingOccurrences(of: "年", with: "年\u{2060}"))
                    .foregroundColor(AccessibilityColors.homeInkSoft)
            }
            .font(.footnote)
        }
    }

    @ViewBuilder private var unpaidLink: some View {
        if let targetChild = viewModel.selectedChild
            ?? viewModel.unpaidPeriods.first.flatMap({ period in
                viewModel.children.first { $0.id == period.childId }
            }) {
            let initialMonth = (viewModel.unpaidPeriods.first { $0.childId == targetChild.id }?.date) ?? Date()
            NavigationLink(destination: monthlySummaryView(for: targetChild, initialMonth: initialMonth)) {
                HStack(spacing: 6) {
                    Text("お小遣いを確認")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Image(systemName: "arrow.right").font(.caption)
                }
                .foregroundColor(AccessibilityColors.homeAccentText)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: AppRadius.medium)
                        .fill(AccessibilityColors.homePage)
                )
            }
            // 省いた説明の文は、読み上げでは伝える
            .accessibilityHint(viewModel.unpaidWarningMessage ?? "")
            .accessibilityIdentifier("home_unpaid_summary_link")
        }
    }
}
