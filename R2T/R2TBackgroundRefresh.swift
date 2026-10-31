import Foundation
import BackgroundTasks
import UIKit

@MainActor
final class R2TBackgroundRefresh {
    static let shared = R2TBackgroundRefresh()
    static let identifier = "lat.r2t.background.refresh"

    private init() {}

    func register() {
        let registered = BGTaskScheduler.shared.register(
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

        UserDefaults.standard.set(
            registered ? "Qeydiyyat uğurludur" : "Qeydiyyat uğursuzdur",
            forKey: "r2t_bg_registration"
        )
    }

    func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: Self.identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)

        do {
            try BGTaskScheduler.shared.submit(request)
            UserDefaults.standard.set(
                "Tapşırıq planlaşdırıldı",
                forKey: "r2t_bg_schedule"
            )
            print("R2T: Background Refresh planlaşdırıldı")
        } catch {
            let message = "Planlaşdırma xətası: \(error.localizedDescription)"
            UserDefaults.standard.set(message, forKey: "r2t_bg_schedule")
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
        let defaults = UserDefaults.standard
        defaults.set(Date().timeIntervalSince1970, forKey: "r2t_bg_last_attempt")
        defaults.set("Yoxlama başladı", forKey: "r2t_bg_status")

        let user: [String: Any]
        do {
            user = try await R2TAPI.currentUser()
        } catch {
            defaults.set("Server xətası (/api/me): \(error.localizedDescription)",
                         forKey: "r2t_bg_status")
            defaults.set(Date().timeIntervalSince1970, forKey: "r2t_bg_last_finished")
            return
        }

        let myID = (user["id"] as? Int)
            ?? (user["id"] as? NSNumber)?.intValue
            ?? -1

        guard myID > 0 else {
            defaults.set("İstifadəçi ID-si tapılmadı", forKey: "r2t_bg_status")
            defaults.set(Date().timeIntervalSince1970, forKey: "r2t_bg_last_finished")
            return
        }

        var checkedGroups = 0
        var checkedChats = 0
        var errors: [String] = []

        do {
            let groups = try await R2TAPI.groups()

            for group in groups {
                guard !Task.isCancelled else {
                    defaults.set("Yoxlama vaxt limiti səbəbindən dayandırıldı",
                                 forKey: "r2t_bg_status")
                    return
                }

                let groupID = (group["id"] as? Int)
                    ?? (group["id"] as? NSNumber)?.intValue
                    ?? 0

                guard groupID > 0 else { continue }

                do {
                    let messages = try await R2TAPI.groupMessages(groupID)
                    let name = group["name"] as? String ?? "Qrup"

                    R2TNotificationManager.shared.observeMessages(
                        messages,
                        conversationID: "group-\(groupID)",
                        currentUserID: myID,
                        title: name
                    )
                    checkedGroups += 1
                } catch {
                    errors.append("Qrup \(groupID): \(error.localizedDescription)")
                }
            }
        } catch {
            errors.append("Qruplar: \(error.localizedDescription)")
        }

        do {
            let conversations = try await R2TAPI.privateConversations()

            for conversation in conversations {
                guard !Task.isCancelled else {
                    defaults.set("Yoxlama vaxt limiti səbəbindən dayandırıldı",
                                 forKey: "r2t_bg_status")
                    return
                }

                let userID = (conversation["user_id"] as? Int)
                    ?? (conversation["user_id"] as? NSNumber)?.intValue
                    ?? (conversation["other_user_id"] as? Int)
                    ?? (conversation["other_user_id"] as? NSNumber)?.intValue
                    ?? (conversation["id"] as? Int)
                    ?? (conversation["id"] as? NSNumber)?.intValue
                    ?? 0

                guard userID > 0, userID != myID else { continue }

                do {
                    let messages = try await R2TAPI.privateMessages(userID)
                    let name = conversation["name"] as? String
                        ?? conversation["username"] as? String
                        ?? "İstifadəçi"

                    R2TNotificationManager.shared.observeMessages(
                        messages,
                        conversationID: "private-\(myID)-\(userID)",
                        currentUserID: myID,
                        title: name
                    )
                    checkedChats += 1
                } catch {
                    errors.append("Şəxsi söhbət \(userID): \(error.localizedDescription)")
                }
            }
        } catch {
            errors.append("Şəxsi söhbətlər: \(error.localizedDescription)")
        }

        let status: String
        if errors.isEmpty {
            status = "Uğurlu: \(checkedGroups) qrup, \(checkedChats) şəxsi söhbət yoxlandı"
        } else {
            status = "\(checkedGroups) qrup, \(checkedChats) şəxsi söhbət; Xəta: \(errors.prefix(2).joined(separator: " | "))"
        }

        defaults.set(status, forKey: "r2t_bg_status")
        defaults.set(Date().timeIntervalSince1970, forKey: "r2t_bg_last_finished")
    }
}
