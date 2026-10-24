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

}
