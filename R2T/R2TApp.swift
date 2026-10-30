import SwiftUI
import GoogleSignIn
import UIKit
import UserNotifications

@main
struct R2TApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
                .onAppear {
                    R2TLocalization.shared.syncSystemLanguage()
                    R2TNotificationManager.shared.configure()
                    R2TNotificationManager.shared.requestPermission()
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: UIApplication.willEnterForegroundNotification
                )) { _ in
                    R2TLocalization.shared.syncSystemLanguage()
                }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error = error {
                print("R2T bildiriş icazəsi xətası: \(error.localizedDescription)")
            } else {
                print("R2T bildiriş icazəsi: \(granted)")
            }
        }
    }
}
