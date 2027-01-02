import XCTest
import SwiftUI
@testable import OtetsudaiCoin

final class BrandColorsTests: XCTestCase {

    // ボタンラベルは 17pt semibold = WCAG large text 基準 (3.0:1)
    func testBrandPrimaryContrastOnWhiteTextMeetsLargeTextAA() {
        let ratio = AccessibilityColors.brandPrimary.contrastRatio(with: .white)
        XCTAssertGreaterThanOrEqual(ratio, 3.0, "brandPrimary は白文字ボタン地に使う (actual: \(ratio))")
    }

    func testBrandSecondaryContrastOnWhiteTextMeetsLargeTextAA() {
        let ratio = AccessibilityColors.brandSecondary.contrastRatio(with: .white)
        XCTAssertGreaterThanOrEqual(ratio, 3.0, "brandSecondary は白文字ボタン地に使う (actual: \(ratio))")
    }

    func testBrandPrimaryDarkContrastOnWhiteMeetsAA() {
        let ratio = AccessibilityColors.brandPrimaryDark.contrastRatio(with: .white)
        XCTAssertGreaterThanOrEqual(ratio, 4.5, "押下状態・強調用は AA (actual: \(ratio))")
    }

    func testBrandSurfaceWarmIsLightBackground() {
        // 淡背景は黒文字が AA (4.5:1) で載ること
        let ratio = AccessibilityColors.brandSurfaceWarm.contrastRatio(with: .black)
        XCTAssertGreaterThanOrEqual(ratio, 4.5, "brandSurfaceWarm は淡背景 (actual: \(ratio))")
    }

    // MARK: - primaryBlue (#151 ダークモード3)

    /// 外観を指定して動的色を解決する (SwiftUI Color は trait 無しでは light で解決される)
    private func resolved(_ color: Color, _ style: UIUserInterfaceStyle) -> Color {
        Color(UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)))
    }

    // primaryBlue は背景上の文字 (月のまとめの「回」の数字) と図形に使う
    func testPrimaryBlueOnLightBackgroundMeetsAA() {
        let ratio = resolved(AccessibilityColors.primaryBlue, .light).contrastRatio(with: .white)
        XCTAssertGreaterThanOrEqual(ratio, 4.5, "light の白地 (actual: \(ratio))")
    }

    // MARK: - Splash (#151 ダークモード1 / #18 の新アイコンに揃える)

    // 「読み込み中...」は footnote (13pt) なので、グラデの両端どちらに対しても AA (4.5:1)
    func testSplashTextOnLightBackgroundMeetsAA() {
        let text = resolved(AccessibilityColors.splashText, .light)
        for (name, bg) in [("top", AccessibilityColors.splashBackgroundTop), ("bottom", AccessibilityColors.splashBackgroundBottom)] {
            let ratio = text.contrastRatio(with: resolved(bg, .light))
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "light の \(name) (actual: \(ratio))")
        }
    }

    func testSplashTextOnDarkBackgroundMeetsAA() {
        let text = resolved(AccessibilityColors.splashText, .dark)
        for (name, bg) in [("top", AccessibilityColors.splashBackgroundTop), ("bottom", AccessibilityColors.splashBackgroundBottom)] {
            let ratio = text.contrastRatio(with: resolved(bg, .dark))
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "dark の \(name) (actual: \(ratio))")
        }
    }

    // 起動画面の色は asset catalog にしか置けないので、Splash のグラデの始点と値がずれないことをここで見る
    func testLaunchBackgroundAssetMatchesSplashBackgroundTop() throws {
        for style in [UIUserInterfaceStyle.light, .dark] {
            let trait = UITraitCollection(userInterfaceStyle: style)
            let asset = try XCTUnwrap(UIColor(named: "LaunchBackground", in: .main, compatibleWith: trait), "LaunchBackground の asset が読めない")
                .resolvedColor(with: trait)
            let splash = UIColor(AccessibilityColors.splashBackgroundTop).resolvedColor(with: trait)
            var a = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0), alpha: CGFloat(0))
            var s = a
            asset.getRed(&a.r, green: &a.g, blue: &a.b, alpha: &a.alpha)
            splash.getRed(&s.r, green: &s.g, blue: &s.b, alpha: &s.alpha)
            for (name, x, y) in [("r", a.r, s.r), ("g", a.g, s.g), ("b", a.b, s.b)] {
                XCTAssertEqual(x, y, accuracy: 0.005, "\(style == .dark ? "dark" : "light") の \(name) (asset: \(asset), splash: \(splash))")
            }
        }
    }

    func testPrimaryBlueOnDarkCardBackgroundMeetsAA() {
        // dark のカード背景 = secondarySystemGroupedBackground (#1C1C1E)
        let darkCard = Color(hex: "#1C1C1E")!
        let ratio = resolved(AccessibilityColors.primaryBlue, .dark).contrastRatio(with: darkCard)
        XCTAssertGreaterThanOrEqual(ratio, 4.5, "dark のカード地 (actual: \(ratio))")
    }

    // MARK: - ホーム (#149・#278)

    /// ホームの文字は、明るい表示でも暗い表示でも、載る地の上で AA (4.5:1)
    func testHomeTextColorsMeetAA() {
        let pairs: [(String, Color, Color)] = [
            ("帯の白い文字", .white, AccessibilityColors.homeBand),
            ("白いボタンの文字", AccessibilityColors.brandPrimaryDark, .white),
            ("文字/地", AccessibilityColors.homeInk, AccessibilityColors.homePage),
            ("文字/札", AccessibilityColors.homeInk, AccessibilityColors.cardBackgroundGrouped),
            ("補助/地", AccessibilityColors.homeInkSoft, AccessibilityColors.homePage),
            ("補助/札", AccessibilityColors.homeInkSoft, AccessibilityColors.cardBackgroundGrouped),
            ("押せる文字/地", AccessibilityColors.homeAccentText, AccessibilityColors.homePage),
            ("押せる文字/札", AccessibilityColors.homeAccentText, AccessibilityColors.cardBackgroundGrouped)
        ]
        for style in [UIUserInterfaceStyle.light, .dark] {
            for (name, text, background) in pairs {
                let ratio = resolved(text, style).contrastRatio(with: resolved(background, style))
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(style == .dark ? "dark" : "light") の \(name) (actual: \(ratio))")
            }
        }
    }
}
