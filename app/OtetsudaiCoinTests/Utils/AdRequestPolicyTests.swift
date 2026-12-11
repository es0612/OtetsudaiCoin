import XCTest
import GoogleMobileAds
@testable import OtetsudaiCoin

/// #302: 記録画面を一緒に見る子どもに、年齢に合わない広告を出さない
@MainActor
final class AdRequestPolicyTests: XCTestCase {

    func test_apply_limitsContentToGeneralAndMarksChildDirected() {
        // 共有の設定 (MobileAds.shared) ではなく新しいインスタンスで確かめる。
        // 共有の設定を書き換えると、下の「起動時に設定済みか」のテストが空振りになる
        let configuration = RequestConfiguration()
        XCTAssertNil(configuration.maxAdContentRating)
        XCTAssertNil(configuration.tagForChildDirectedTreatment)

        AdRequestPolicy.apply(to: configuration)

        XCTAssertEqual(configuration.maxAdContentRating, .general)
        XCTAssertEqual(configuration.tagForChildDirectedTreatment?.boolValue, true)
    }

    func test_appLaunch_sharedConfigurationAlreadyHasPolicy() {
        // ユニットテストはアプリを起動した後に走る。AppDelegate が起動時に設定していれば、
        // ここで何も呼ばなくても共有の設定に入っている (AppDelegate からの呼び出しの配線の確認)
        let shared = MobileAds.shared.requestConfiguration

        XCTAssertEqual(shared.maxAdContentRating, .general)
        XCTAssertEqual(shared.tagForChildDirectedTreatment?.boolValue, true)
    }
}
