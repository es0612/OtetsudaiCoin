import SwiftUI

/// 下のふちがゆるく丸い帯
struct HomeBandShape: Shape {
    var depth: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY - depth),
                control: CGPoint(x: rect.midX, y: rect.maxY + depth)
            )
            path.closeSubpath()
        }
    }
}

/// ホームの上の帯。今月、家族でためたコインと瓶、その下に「きょうの お手伝いを つける」(#149)
struct HomeHeaderView: View {
    let totalCoins: Int
    let onRecord: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// iPad の広い画面では、瓶と数字を大きくする
    private var isLarge: Bool { DeviceInfo.isIPad && horizontalSizeClass == .regular }

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            total
            // お知らせが出ていても、子どもが増えても、主役のボタンはいつも同じ場所にある
            Button(action: onRecord) {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle.fill")
                    Text("きょうの お手伝いを つける")
                        .minimumScaleFactor(0.8)
                }
            }
            .buttonStyle(HomePrimaryButtonStyle())
            .accessibilityIdentifier("home_record_button")
            .frame(maxWidth: 480)
            .padding(.horizontal, DeviceInfo.contentPadding)
        }
        .padding(.top, AppSpacing.md)
        .padding(.bottom, 38)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                AccessibilityColors.homePage
                HomeBandShape().fill(AccessibilityColors.homeBand)
            }
        }
    }

    private var total: some View {
        VStack(spacing: 0) {
            Text("今月、かぞくで ためた")
                .font(.system(isLarge ? .title2 : .headline, design: .rounded).weight(.heavy))
            CoinAmountText(amount: totalCoins, baseSize: isLarge ? 84 : 58)
                // 帯はホームの見出しを兼ねる。文字が最大でも、下の子どもの札が見えるようにする
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            if !typeSize.isAccessibilitySize {
                CoinJarView(coinCount: CoinPile.inJar(amount: totalCoins), scale: isLarge ? 1.5 : 1)
                    .padding(.top, AppSpacing.md)
            }
        }
        .foregroundColor(.white)
        .multilineTextAlignment(.center)
        .padding(.horizontal, AppSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("home_family_total")
    }
}

/// 大きい数字と、小さい「コイン」
struct CoinAmountText: View {
    let amount: Int
    let unitFont: Font
    @ScaledMetric private var size: CGFloat

    init(amount: Int, baseSize: CGFloat, unitFont: Font = .system(.title3, design: .rounded).weight(.heavy)) {
        self.amount = amount
        self.unitFont = unitFont
        _size = ScaledMetric(wrappedValue: baseSize, relativeTo: .largeTitle)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(amount)")
                .font(.system(size: size, weight: .black, design: .rounded))
                .contentTransition(.numericText())
            Text("コイン")
                .font(unitFont)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

/// 子ども 1 人の札。押すと選ばれて、下に「月のまとめ」「お手伝い履歴」が開く
struct HomeChildCard<Entries: View>: View {
    let child: Child
    let summary: ChildMonthSummary?
    let isOpen: Bool
    let onSelect: () -> Void
    @ViewBuilder let entries: () -> Entries
    @Environment(\.dynamicTypeSize) private var typeSize

    private var themeColor: Color { Color(hex: child.themeColor) ?? AccessibilityColors.brandPrimary }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Button(action: onSelect) {
                face.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOpen ? .isSelected : [])
            .accessibilityIdentifier("child_button")

            if isOpen {
                entries()
                    .transition(.opacity)
            }
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(AccessibilityColors.cardBackgroundGrouped)
                .appShadow(AppShadow.cardElevated)
        )
    }

    private var face: some View {
        HStack(alignment: .center, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(themeColor)
                        .frame(width: 40, height: 40)
                        .overlay(
                            Text(String(child.name.prefix(1)))
                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .accessibilityHidden(true)
                    Text(child.name)
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                }
                CoinAmountText(
                    amount: summary?.coins ?? 0,
                    baseSize: 38,
                    unitFont: .system(.subheadline, design: .rounded).weight(.heavy)
                )
                detail
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundColor(AccessibilityColors.homeInkSoft)
            }
            .foregroundColor(AccessibilityColors.homeInk)
            Spacer(minLength: 0)
            if !typeSize.isAccessibilitySize {
                CoinStackView(coinCount: CoinPile.inStack(amount: summary?.coins ?? 0))
            }
            if !isOpen {
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.heavy))
                    .foregroundColor(AccessibilityColors.homeInkSoft)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var detail: some View {
        if let summary, summary.recordCount > 0 {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    recordCountText(summary)
                    streakText(summary)
                }
            } else {
                HStack(spacing: 6) {
                    recordCountText(summary)
                    if summary.streakDays >= 2 {
                        Text(verbatim: "・").accessibilityHidden(true)
                    }
                    streakText(summary)
                }
            }
        } else {
            Text("今月のお手伝いは、これから")
        }
    }

    private func recordCountText(_ summary: ChildMonthSummary) -> some View {
        Text("\(summary.recordCount) 回")
    }

    /// 1 日だけのときは「つづいてる」と言わない
    @ViewBuilder private func streakText(_ summary: ChildMonthSummary) -> some View {
        if summary.streakDays >= 2 {
            Text("\(summary.streakDays) 日つづいてる")
        }
    }
}

/// 札の中の入口（月のまとめ・お手伝い履歴）
struct HomeEntryLabel: View {
    let icon: String
    let title: LocalizedStringKey
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            // 英語の「Monthly Summary」も、ふつうの文字では 1 行に収める
            Text(title)
                .multilineTextAlignment(.leading)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(0.75)
        }
        .font(.system(.subheadline, design: .rounded).weight(.heavy))
        .foregroundColor(AccessibilityColors.homeAccentText)
        .padding(.horizontal, AppSpacing.sm)
        .padding(.vertical, AppSpacing.sm)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                .fill(AccessibilityColors.homePage)
        )
        .contentShape(Rectangle())
    }
}

/// ホームの主役のボタン。帯の上に白く浮き、押すと沈む
struct HomePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let depth: CGFloat = configuration.isPressed ? 1 : 5
        return configuration.label
            .font(.system(.title3, design: .rounded).weight(.heavy))
            .foregroundColor(AccessibilityColors.brandPrimaryDark)
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, AppSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(.white)
                    .background(
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(AccessibilityColors.homeButtonEdge)
                            .offset(y: depth)
                    )
            )
            .offset(y: 5 - depth)
            .padding(.bottom, 5)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
