import Foundation
import Security

/// Optional live Claude limits. Reads the OAuth access token that Claude Code itself stored in the
/// Keychain and asks Anthropic's usage endpoint, the same numbers the Claude app shows.
/// The token stays in memory for one request: never logged, never written, never refreshed here.
enum ClaudeLiveUsage {
    static let prefKey = "keynotch_claude_live_usage"
    static var isEnabled: Bool { (UserDefaults.standard.object(forKey: prefKey) as? Bool) ?? true }
    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    
    /// Pulls the access token out of the credentials JSON. Expired tokens are rejected.
    static func token(fromCredentials data: Data, now: Date = Date()) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let oauth = root["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String, !token.isEmpty else { return nil }
        if let expires = (oauth["expiresAt"] as? NSNumber)?.doubleValue, expires / 1000 <= now.timeIntervalSince1970 { return nil }
        return token
    }
    
    private static func readToken() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "Claude Code-credentials",
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return token(fromCredentials: data)
    }
    
    /// Calls back on the main queue with nil on any failure so the caller keeps its snapshot.
    static func fetch(using session: URLSession, completion: @escaping (ClaudeUsage?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            guard isEnabled, let token = readToken() else { return DispatchQueue.main.async { completion(nil) } }
            var request = URLRequest(url: endpoint)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
            session.dataTask(with: request) { data, response, _ in
                let ok = (response as? HTTPURLResponse)?.statusCode == 200
                let usage = ok ? data.flatMap { ClaudeUsage.parseLive($0) } : nil
                DispatchQueue.main.async { completion(usage) }
            }.resume()
        }
    }
}
