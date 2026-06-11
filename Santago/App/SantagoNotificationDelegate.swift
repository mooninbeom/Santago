import UIKit
import UserNotifications
import NMapsMap
import FirebaseCore
import FirebaseCrashlytics

final class SantagoNotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        FirebaseApp.configure()

        #if DEBUG
        triggerCrashlyticsTestCrashIfRequested()
        #endif
        
        if let clientID = Bundle.main.object(forInfoDictionaryKey: "NAVER_CLIENT_ID") as? String {
            NMFAuthManager.shared().ncpKeyId = clientID
        }
        
        return true
    }

    #if DEBUG
    private func triggerCrashlyticsTestCrashIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains("-SantagoCrashlyticsTestCrash") else {
            return
        }

        Crashlytics.crashlytics().log("Crashlytics test crash requested.")
        fatalError("Crashlytics test crash")
    }
    #endif

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
