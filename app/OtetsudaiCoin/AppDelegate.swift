import UIKit
import UserNotifications
import GoogleMobileAds

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // 最初の広告リクエストより前に、内容の上限と子ども向けの扱いを設定する (#302)
        AdRequestPolicy.apply(to: MobileAds.shared.requestConfiguration)
        MobileAds.shared.start(completionHandler: nil)
        return true
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        handleNotificationTap(identifier: response.notification.request.identifier)
        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // MARK: - Internal

    func handleNotificationTap(identifier: String) {
        switch identifier {
        case PaymentReminderNotificationService.notificationIdentifier:
            NotificationCenter.default.post(name: .navigateToHome, object: nil)
        default:
            NotificationCenter.default.post(name: .navigateToRecord, object: nil)
        }
    }
}
