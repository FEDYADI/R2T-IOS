import SwiftUI
import GoogleSignIn
import UIKit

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
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: UIApplication.willEnterForegroundNotification
                )) { _ in
                    R2TLocalization.shared.syncSystemLanguage()
                }
        }
    }
}
