import Foundation
import BackgroundTasks
import UIKit

@MainActor
final class R2TBackgroundRefresh {
    static let shared = R2TBackgroundRefresh()
    static let identifier = "lat.r2t.background.refresh"

    private init() {}

    func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.identifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }

            Task { @MainActor in
                await self.handle(refreshTask)
            }
        }
    }

    func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: Self.identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)

        do {
            try BGTaskScheduler.shared.submit(request)
            print("R2T: Background Refresh planlaşdırıldı")
        } catch {
            print("R2T Background Refresh xətası: \(error.localizedDescription)")
        }
    }

    private func handle(_ task: BGAppRefreshTask) async {
        schedule()

        let work = Task { @MainActor in
            await checkMessages()
        }

        task.expirationHandler = {
            work.cancel()
        }

        await work.value
        task.setTaskCompleted(success: !work.isCancelled)
    }

    private func checkMessages() async {
        guard let user = try? await R2TAPI.currentUser() else { return }

        let myID = (user["id"] as? Int)
            ?? (user["id"] as? NSNumber)?.intValue
            ?? -1

        guard myID > 0 else { return }

        if let groups = try? await R2TAPI.groups() {
            for group in groups {
                guard !Task.isCancelled else { return }

                let groupID = (group["id"] as? Int)
                    ?? (group["id"] as? NSNumber)?.intValue
                    ?? 0

                guard groupID > 0 else { continue }

                if let messages = try? await R2TAPI.groupMessages(groupID) {
                    let name = group["name"] as? String ?? "Qrup"

                    R2TNotificationManager.shared.observeMessages(
                        messages,
                        conversationID: "group-\(groupID)",
                        currentUserID: myID,
                        title: name
                    )
                }
            }
        }

        if let conversations = try? await R2TAPI.privateConversations() {
            for conversation in conversations {
                guard !Task.isCancelled else { return }

                let userID = (conversation["user_id"] as? Int)
                    ?? (conversation["user_id"] as? NSNumber)?.intValue
                    ?? (conversation["other_user_id"] as? Int)
                    ?? (conversation["other_user_id"] as? NSNumber)?.intValue
                    ?? (conversation["id"] as? Int)
                    ?? (conversation["id"] as? NSNumber)?.intValue
                    ?? 0

                guard userID > 0, userID != myID else { continue }

                if let messages = try? await R2TAPI.privateMessages(userID) {
                    let name = conversation["name"] as? String
                        ?? conversation["username"] as? String
                        ?? "İstifadəçi"

                    R2TNotificationManager.shared.observeMessages(
                        messages,
                        conversationID: "private-\(myID)-\(userID)",
                        currentUserID: myID,
                        title: name
                    )
                }
            }
        }
    }
}
