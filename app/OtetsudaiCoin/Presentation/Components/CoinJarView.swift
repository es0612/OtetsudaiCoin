import SwiftUI

/// 横から見たコイン 1 枚。アイコンのコインと同じ金色（明るい表示でも暗い表示でも同じ）
struct CoinView: View {
    var width: CGFloat = 40

    private var height: CGFloat { width * 0.48 }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(AccessibilityColors.coinEdge)
                .offset(y: width * 0.09)
            Ellipse()
                .fill(AccessibilityColors.brandAccent)
            Ellipse()
                .stroke(AccessibilityColors.coinLine, lineWidth: max(1, width * 0.035))
                .frame(width: width * 0.66, height: height * 0.6)
        }
        .frame(width: width, height: height)
    }
}

/// コインの入った瓶。出たときと増えたときに、上からコインが落ちてくる
struct CoinJarView: View {
    let coinCount: Int
    /// 瓶のふち。帯の上では白、地の上では帯の色
    var outline: Color = .white
    /// iPad は大きくする
    var scale: CGFloat = 1

    static let size = CGSize(width: 232, height: 148)
    private static let coinsPerRow = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownCount = 0

    private var size: CGSize { CGSize(width: Self.size.width * scale, height: Self.size.height * scale) }
    private var glass: RoundedRectangle { RoundedRectangle(cornerRadius: 34 * scale, style: .continuous) }

    var body: some View {
        ZStack(alignment: .top) {
            glass.fill(outline.opacity(0.16))
            ZStack {
                ForEach(0..<shownCount, id: \.self) { index in
                    let position = Self.position(of: index)
                    CoinView(width: 40 * scale)
                        .rotationEffect(.degrees(Self.angle(of: index)))
                        .position(x: position.x * scale, y: position.y * scale)
                        .transition(transition(of: index))
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(glass)
            glass.strokeBorder(outline, lineWidth: 5 * scale)
            Capsule()
                .fill(outline)
                .frame(width: size.width - 36 * scale, height: 20 * scale)
                .offset(y: -9 * scale)
        }
        .frame(width: size.width, height: size.height)
        .padding(.top, 9 * scale)
        .accessibilityHidden(true)
        .onAppear { show(coinCount) }
        .onChange(of: coinCount) { _, count in show(count) }
    }

    private func show(_ count: Int) {
        guard shownCount != count else { return }
        if reduceMotion {
            shownCount = count
        } else {
            withAnimation(.spring(duration: 0.5, bounce: 0.25)) { shownCount = count }
        }
    }

    private func transition(of index: Int) -> AnyTransition {
        guard !reduceMotion else { return .identity }
        return .offset(y: -size.height)
            .combined(with: .opacity)
            .animation(.spring(duration: 0.5, bounce: 0.25).delay(Double(index) * 0.02))
    }

    /// 下の段から順に、少しずつずらして置く（毎回同じ並びになるように、乱数は使わない）
    static func position(of index: Int) -> CGPoint {
        let (row, column) = (index / coinsPerRow, index % coinsPerRow)
        return CGPoint(
            x: 26 + CGFloat(column) * 34 + (row.isMultiple(of: 2) ? 0 : 11) + CGFloat(index * 7 % 5 - 2),
            y: size.height - 21 - CGFloat(row) * 20 + CGFloat(index * 11 % 5 - 2)
        )
    }

    static func angle(of index: Int) -> Double {
        Double(index * 37 % 25 - 12)
    }
}

/// 積んだコイン。まだ 0 のときは、置く場所だけを点線で見せる
struct CoinStackView: View {
    let coinCount: Int

    private static let coinWidth: CGFloat = 46
    private static let step: CGFloat = 8

    var body: some View {
        ZStack(alignment: .bottom) {
            if coinCount == 0 {
                Ellipse()
                    .stroke(AccessibilityColors.homeInkSoft.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .frame(width: Self.coinWidth, height: Self.coinWidth * 0.48)
            } else {
                ForEach(0..<coinCount, id: \.self) { index in
                    CoinView(width: Self.coinWidth)
                        .offset(x: CGFloat(index * 7 % 5 - 2), y: -CGFloat(index) * Self.step)
                }
            }
        }
        .frame(width: Self.coinWidth + 6, height: 104, alignment: .bottom)
        .padding(.bottom, 4)
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 32) {
        CoinJarView(coinCount: 24)
            .padding(32)
            .background(AccessibilityColors.homeBand)
        HStack {
            CoinStackView(coinCount: 0)
            CoinStackView(coinCount: 6)
        }
    }
}
