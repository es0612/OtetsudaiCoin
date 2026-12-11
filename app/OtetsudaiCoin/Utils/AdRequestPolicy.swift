import GoogleMobileAds

/// すべての広告リクエストに効く、広告の内容の上限と子ども向けの扱い (#302)。
///
/// バナーは記録画面 (子どもがコインの演出を一緒に見る) に出る。`npa=1` (#22) は
/// 「パーソナライズしない」だけで、広告の内容が年齢に合うかには効かないので、SDK 側で指定する。
/// SDK から指定した上限は、AdMob の管理画面の設定より優先される。
enum AdRequestPolicy {
    /// `MobileAds.shared.start` の前に、`MobileAds.shared.requestConfiguration` へ適用する
    static func apply(to configuration: RequestConfiguration) {
        // 広告の内容は一般向け (G) まで
        configuration.maxAdContentRating = .general
        // 子ども向け (COPPA) として扱う。プライバシーポリシーの「主に13歳未満のお子様を対象」に合わせる。
        // SDK 12.14.0 のヘッダーにあるのはこのタグ (`ageRestrictedTreatment` は無い)
        configuration.tagForChildDirectedTreatment = true
    }
}
