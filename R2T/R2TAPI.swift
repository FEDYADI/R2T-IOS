import Foundation
import Security

enum R2TAPI {
    static let baseURL = URL(string: "https://api.r2t.lat")!
    private static let service = "lat.r2t.app"

    enum APIError: LocalizedError {
        case invalidResponse
        case server(String)

        var errorDescription: String? {
            switch self {
            case .invalidResponse:
                return "Server cavabı oxunmadı."
            case .server(let message):
                return message
            }
        }
    }

    static func saveToken(_ token: String) throws {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "session",
            kSecValueData as String: data
        ]

        SecItemDelete(query as CFDictionary)

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(
                domain: NSOSStatusErrorDomain,
                code: Int(status)
            )
        }
    }

    static func loadToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "session",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        guard SecItemCopyMatching(
            query as CFDictionary,
            &result
        ) == errSecSuccess,
        let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    static func deleteToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "session"
        ]

        SecItemDelete(query as CFDictionary)
    }

    static func request(
        _ method: String,
        _ path: String,
        body: [String: Any]? = nil,
        authenticated: Bool = false
    ) async throws -> [String: Any] {
        let url = baseURL.appendingPathComponent(
            String(path.dropFirst())
        )

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue(
            "application/json",
            forHTTPHeaderField: "Accept"
        )
        request.setValue(
            "application/json; charset=UTF-8",
            forHTTPHeaderField: "Content-Type"
        )

        if authenticated, let token = loadToken() {
            request.setValue(
                "Bearer \(token)",
                forHTTPHeaderField: "Authorization"
            )
        }

        if let body {
            request.httpBody = try JSONSerialization.data(
                withJSONObject: body
            )
        }

        let (data, response) = try await URLSession.shared.data(
            for: request
        )

        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        let json = (
            try? JSONSerialization.jsonObject(with: data)
        ) as? [String: Any] ?? [:]

        guard (200..<400).contains(http.statusCode) else {
            throw APIError.server(
                json["error"] as? String
                ?? "Server xətası: HTTP \(http.statusCode)"
            )
        }

        return json
    }

    static func login(
        email: String,
        password: String
    ) async throws -> [String: Any] {
        let result = try await request(
            "POST",
            "/api/login",
            body: [
                "email": email,
                "password": password
            ]
        )

        if let token = result["token"] as? String,
           !token.isEmpty {
            try saveToken(token)
        }

        return result
    }

    static func currentUser() async throws -> [String: Any] {
        try await request(
            "GET",
            "/api/me",
            authenticated: true
        )
    }


    static func publicMessages() async throws -> [[String: Any]] {
        let result = try await request(
            "GET",
            "/api/public/messages",
            authenticated: true
        )
        return result["messages"] as? [[String: Any]] ?? []
    }

    static func sendPublicMessage(_ message: String) async throws {
        _ = try await request(
            "POST",
            "/api/public/messages",
            body: ["message": message],
            authenticated: true
        )
    }


    // R2T-nin mövcud post lentini istifadə edir.
    static func posts() async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/posts", authenticated: true
        )
        return result["posts"] as? [[String: Any]] ?? []
    }

    static func createPost(_ content: String) async throws {
        _ = try await request(
            "POST", "/api/posts",
            body: ["content": content],
            authenticated: true
        )
    }

    static func togglePostLike(_ id: Int) async throws -> [String: Any] {
        try await request(
            "POST", "/api/posts/\(id)/like",
            body: [:],
            authenticated: true
        )
    }

    static func togglePostRepost(_ id: Int) async throws -> [String: Any] {
        try await request(
            "POST", "/api/posts/\(id)/repost",
            body: [:],
            authenticated: true
        )
    }

    static func postComments(_ id: Int) async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/posts/\(id)/comments",
            authenticated: true
        )
        return result["comments"] as? [[String: Any]] ?? []
    }

    static func addPostComment(_ id: Int, content: String) async throws {
        _ = try await request(
            "POST", "/api/posts/\(id)/comments",
            body: ["content": content],
            authenticated: true
        )
    }


    static func updateProfile(name: String, username: String, bio: String) async throws -> [String: Any] {
        try await request(
            "PUT",
            "/api/profile",
            body: ["name": name, "username": username, "bio": bio],
            authenticated: true
        )
    }

    static func uploadProfileImage(_ data: Data, cover: Bool, mimeType: String, fileExtension: String) async throws -> [String: Any] {
        let path = cover ? "/api/profile/cover" : "/api/profile/avatar"
        let boundary = "R2TBoundary-\(UUID().uuidString)"
        let url = baseURL.appendingPathComponent(String(path.dropFirst()))

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        guard let token = loadToken(), !token.isEmpty else {
            throw APIError.server("Sessiya bitib. Yenidən daxil ol.")
        }
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"image\"; filename=\"\(cover ? "cover" : "avatar").\(fileExtension)\"\r\n".utf8))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        req.httpBody = body

        let (responseData, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        let json = (try? JSONSerialization.jsonObject(with: responseData)) as? [String: Any] ?? [:]
        guard (200..<400).contains(http.statusCode) else {
            throw APIError.server(json["error"] as? String ?? "Şəkil yüklənmədi (HTTP \(http.statusCode))")
        }
        return json
    }

    static func messagePrivacy() async throws -> Bool {
        let result = try await request(
            "GET",
            "/api/privacy/messages",
            authenticated: true
        )
        return result["enabled"] as? Bool ?? true
    }

    static func setMessagePrivacy(_ enabled: Bool) async throws -> Bool {
        let result = try await request(
            "PUT",
            "/api/privacy/messages",
            body: ["enabled": enabled],
            authenticated: true
        )
        return result["enabled"] as? Bool ?? enabled
    }


    static func emailNotificationSettings() async throws -> (enabled: Bool, language: String) {
        let result = try await request(
            "GET",
            "/api/settings/email-notifications",
            authenticated: true
        )
        return (
            result["enabled"] as? Bool ?? false,
            result["language"] as? String ?? "az"
        )
    }

    static func setEmailNotificationSettings(
        _ enabled: Bool,
        language: String
    ) async throws -> Bool {
        let validLanguage = ["az", "en", "ru", "tr"].contains(language)
            ? language : "az"

        let result = try await request(
            "PUT",
            "/api/settings/email-notifications",
            body: [
                "enabled": enabled,
                "language": validLanguage
            ],
            authenticated: true
        )
        return result["enabled"] as? Bool ?? enabled
    }

    static func followerCount(_ id: Int) async throws -> Int {
        let result = try await request("GET", "/api/followers/\(id)", authenticated: true)
        return result["count"] as? Int ?? 0
    }

    static func followingCount(_ id: Int) async throws -> Int {
        let result = try await request("GET", "/api/following-list/\(id)", authenticated: true)
        return (result["users"] as? [[String: Any]] ?? []).count
    }


    static func userProfile(_ id: Int) async throws -> [String: Any] {
        try await request("GET", "/api/users/\(id)", authenticated: true)
    }

    static func userProfilePosts(_ id: Int) async throws -> (posts: [[String: Any]], reposts: [[String: Any]]) {
        let result = try await request("GET", "/api/users/\(id)/profile-posts", authenticated: true)
        return (
            result["posts"] as? [[String: Any]] ?? [],
            result["reposts"] as? [[String: Any]] ?? []
        )
    }

    static func isFollowingUser(_ id: Int) async throws -> Bool {
        let result = try await request("GET", "/api/follow-status/\(id)", authenticated: true)
        return result["following"] as? Bool ?? false
    }

    static func toggleFollowUser(_ id: Int) async throws -> [String: Any] {
        try await request("POST", "/api/follow/\(id)", body: [:], authenticated: true)
    }

    static func unfollowUser(_ id: Int) async throws {
        _ = try await request("DELETE", "/api/follow/\(id)", authenticated: true)
    }


    // Qruplar: Android ilə eyni server API-si
    static func groups() async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/groups", authenticated: true
        )
        return result["groups"] as? [[String: Any]] ?? []
    }

    static func createGroup(
        name: String, description: String
    ) async throws -> [String: Any] {
        let result = try await request(
            "POST", "/api/groups",
            body: ["name": name, "description": description],
            authenticated: true
        )
        guard let group = result["group"] as? [String: Any] else {
            throw APIError.server("Qrup yaradılmadı.")
        }
        return group
    }

    static func joinGroup(inviteToken: String) async throws {
        _ = try await request(
            "POST", "/api/groups/join",
            body: ["invite_token": inviteToken],
            authenticated: true
        )
    }

    static func groupInfo(_ id: Int) async throws -> [String: Any] {
        try await request(
            "GET", "/api/groups/\(id)", authenticated: true
        )
    }

    static func groupMessages(_ id: Int) async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/groups/\(id)/messages",
            authenticated: true
        )
        return result["messages"] as? [[String: Any]] ?? []
    }

    static func sendGroupMessage(
        _ id: Int, message: String
    ) async throws {
        _ = try await request(
            "POST", "/api/groups/\(id)/messages",
            body: ["message": message],
            authenticated: true
        )
    }



    // Qrup parametrləri və üzvlərin idarə edilməsi
    static func updateGroupSettings(
        _ id: Int, settings: [String: Any]
    ) async throws {
        _ = try await request(
            "PUT", "/api/groups/\(id)/settings",
            body: settings, authenticated: true
        )
    }

    static func renewGroupInvite(_ id: Int) async throws -> [String: Any] {
        try await request(
            "POST", "/api/groups/\(id)/invite/renew",
            body: [:], authenticated: true
        )
    }

    static func promoteGroupMember(_ id: Int, userId: Int) async throws {
        _ = try await request(
            "POST", "/api/groups/\(id)/admins",
            body: ["user_id": userId], authenticated: true
        )
    }

    static func removeGroupMember(_ id: Int, userId: Int) async throws {
        _ = try await request(
            "DELETE", "/api/groups/\(id)/members/\(userId)",
            authenticated: true
        )
    }

    static func leaveGroup(_ id: Int) async throws {
        _ = try await request(
            "POST", "/api/groups/\(id)/leave",
            body: [:], authenticated: true
        )
    }

    static func deleteGroup(_ id: Int) async throws {
        _ = try await request(
            "DELETE", "/api/groups/\(id)",
            authenticated: true
        )
    }

    static func uploadGroupAvatar(
        _ id: Int, data: Data
    ) async throws -> [String: Any] {
        let path = "/api/groups/\(id)/avatar"
        let boundary = "R2TBoundary-\(UUID().uuidString)"
        let url = baseURL.appendingPathComponent(String(path.dropFirst()))

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(
            "multipart/form-data; boundary=\(boundary)",
            forHTTPHeaderField: "Content-Type"
        )

        guard let token = loadToken(), !token.isEmpty else {
            throw APIError.server("Sessiya bitib. Yenidən daxil ol.")
        }
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data(
            "Content-Disposition: form-data; name=\"image\"; filename=\"group-\(id).jpg\"\r\n".utf8
        ))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        req.httpBody = body

        let (responseData, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        let json = (try? JSONSerialization.jsonObject(with: responseData))
            as? [String: Any] ?? [:]

        guard (200..<400).contains(http.statusCode) else {
            throw APIError.server(
                json["error"] as? String
                    ?? "Qrup şəkli yüklənmədi (HTTP \(http.statusCode))"
            )
        }
        return json
    }

    // Qeydiyyat və Google autentifikasiyası

    // Şəxsi çat: Android ilə eyni server API-si
    static func privateConversations() async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/conversations", authenticated: true
        )
        return result["conversations"] as? [[String: Any]]
            ?? result["messages"] as? [[String: Any]]
            ?? []
    }

    static func privateMessages(_ userId: Int) async throws -> [[String: Any]] {
        let result = try await request(
            "GET", "/api/messages/\(userId)", authenticated: true
        )
        return result["messages"] as? [[String: Any]] ?? []
    }

    static func sendPrivateMessage(
        receiverId: Int,
        message: String,
        replyToId: Int? = nil
    ) async throws -> [String: Any] {
        var body: [String: Any] = [
            "receiverId": receiverId,
            "message": message
        ]
        if let replyToId, replyToId > 0 {
            body["replyToId"] = replyToId
        }

        let result = try await request(
            "POST", "/api/messages",
            body: body, authenticated: true
        )

        if let success = result["success"] as? Bool, !success {
            throw APIError.server(
                result["error"] as? String ?? "Mesaj göndərilmədi."
            )
        }
        return result
    }

    static func deletePrivateMessage(_ messageId: Int) async throws {
        _ = try await request(
            "DELETE", "/api/messages/\(messageId)",
            authenticated: true
        )
    }

    static func editPrivateMessage(
        _ messageId: Int,
        message: String
    ) async throws -> [String: Any] {
        try await request(
            "PUT", "/api/messages/\(messageId)",
            body: ["message": message],
            authenticated: true
        )
    }

    static func register(
        email: String,
        username: String,
        password: String,
        name: String
    ) async throws -> [String: Any] {
        try await request(
            "POST",
            "/api/register",
            body: [
                "email": email,
                "username": username,
                "password": password,
                "name": name
            ]
        )
    }

    static func verifyEmail(
        email: String,
        code: String
    ) async throws -> [String: Any] {
        let result = try await request(
            "POST",
            "/api/verify-email",
            body: ["email": email, "code": code]
        )

        if let token = result["token"] as? String, !token.isEmpty {
            try saveToken(token)
        }
        return result
    }

    static func resendVerification(email: String) async throws -> [String: Any] {
        try await request(
            "POST",
            "/api/resend-verification",
            body: ["email": email]
        )
    }

    static func googleLogin(idToken: String) async throws -> [String: Any] {
        let result = try await request(
            "POST",
            "/api/auth/google",
            body: ["idToken": idToken]
        )

        if let token = result["token"] as? String, !token.isEmpty {
            try saveToken(token)
        } else {
            throw APIError.server(
                result["error"] as? String ?? "Google ilə giriş tamamlanmadı."
            )
        }
        return result
    }

}
