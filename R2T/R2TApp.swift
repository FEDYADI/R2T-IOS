import SwiftUI
import GoogleSignIn
import UIKit
import UserNotifications

@main
struct R2TApp: App {
    init() {
        R2TBackgroundRefresh.shared.register()
    }
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            ContentView()
            .onChange(of: scenePhase) { phase in
                if phase == .background {
                    R2TBackgroundRefresh.shared.schedule()
                }
            }
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
                .onAppear {
                    R2TLocalization.shared.syncSystemLanguage()
                    R2TNotificationManager.shared.configure()
                    R2TNotificationManager.shared.requestPermission()
                            R2TBackgroundRefresh.shared.schedule()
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
