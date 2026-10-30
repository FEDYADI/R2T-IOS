import Foundation
import UserNotifications

@MainActor
final class R2TNotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = R2TNotificationManager()

    private override init() {
        super.init()
    }

    func configure() {
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error = error {
                print("R2T bildiriş xətası: \(error.localizedDescription)")
            } else {
                print("R2T bildiriş icazəsi: \(granted)")
            }
        }
    }

    func observeMessages(
        _ messages: [[String: Any]],
        conversationID: String,
        currentUserID: Int,
        title: String
    ) {
        let key = "r2t_last_message_\(conversationID)"

        let validMessages = messages.compactMap { message -> (Int, [String: Any])? in
            let id = (message["id"] as? Int)
                ?? (message["id"] as? NSNumber)?.intValue
            guard let id, id > 0 else { return nil }
            return (id, message)
        }

        guard let latestID = validMessages.map({ $0.0 }).max() else {
            return
        }

        let defaults = UserDefaults.standard

        guard defaults.object(forKey: key) != nil else {
            defaults.set(latestID, forKey: key)
            return
        }

        let previousID = defaults.integer(forKey: key)

        let newMessages = validMessages
            .filter { $0.0 > previousID }
            .sorted { $0.0 < $1.0 }

        defaults.set(max(previousID, latestID), forKey: key)

        for (_, message) in newMessages {
            let senderID = (message["sender_id"] as? Int)
                ?? (message["sender_id"] as? NSNumber)?.intValue
                ?? (message["user_id"] as? Int)
                ?? (message["user_id"] as? NSNumber)?.intValue
                ?? 0

            guard senderID > 0, senderID != currentUserID else {
                continue
            }

            let senderName = message["name"] as? String
                ?? message["username"] as? String
                ?? "İstifadəçi"

            let body = message["message"] as? String ?? "Yeni mesaj"

            let content = UNMutableNotificationContent()
            content.title = conversationID.hasPrefix("group-")
                ? "\(title) · \(senderName)"
                : senderName
            content.body = body
            content.sound = .default
            content.threadIdentifier = conversationID

            let request = UNNotificationRequest(
                identifier: "r2t-\(conversationID)-\(senderID)-\(UUID().uuidString)",
                content: content,
                trigger: nil
            )

            UNUserNotificationCenter.current().add(request)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
