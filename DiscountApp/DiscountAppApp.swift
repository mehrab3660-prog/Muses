import SwiftUI
import UIKit
import UserNotifications

/// Shows local notifications as banners even while the app is open.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}

@main
struct DiscountAppApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = DealStore()

    init() {
        Self.applyVazirmatnToUIKit()
    }

    /// Vazirmatn for UIKit-backed chrome (navigation titles, tab bar, segmented controls).
    private static func applyVazirmatnToUIKit() {
        let regular = UIFont(name: "Vazirmatn-Regular", size: 11) ?? .systemFont(ofSize: 11)
        let bold17 = UIFont(name: "Vazirmatn-Bold", size: 17) ?? .boldSystemFont(ofSize: 17)
        let bold32 = UIFont(name: "Vazirmatn-Bold", size: 32) ?? .boldSystemFont(ofSize: 32)
        let seg = UIFont(name: "Vazirmatn-Regular", size: 13) ?? .systemFont(ofSize: 13)
        let coral = UIColor(red: 1.0, green: 90.0 / 255.0, blue: 78.0 / 255.0, alpha: 1)

        UINavigationBar.appearance().titleTextAttributes = [.font: bold17]
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: bold32]
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: seg], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: regular], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: regular], for: .selected)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: seg], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: seg, .foregroundColor: UIColor.white], for: .selected)
        UISegmentedControl.appearance().selectedSegmentTintColor = coral
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .task {
                    await NotificationManager.requestPermission()
                    await store.refresh()
                }
        }
    }
}
