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
    
    /// Who asked: only the AI tab and the refresh button may spend quota; only the button re-asks after Deny
    enum Reason { case background, tab, manual }
    enum TokenResult: Equatable { case ok(String), expired, denied, unavailable }
    
    static let deniedKey = "keynotch_claude_keychain_denied"
    
    static func classify(status: OSStatus, data: Data?, now: Date = Date()) -> TokenResult {
        if status == errSecUserCanceled || status == errSecAuthFailed { return .denied }
        guard status == errSecSuccess, let data = data else { return .unavailable }
        if let token = token(fromCredentials: data, now: now) { return .ok(token) }
        // A readable token that is only too old can be renewed by Claude Code
        return token(fromCredentials: data, now: .distantPast) != nil ? .expired : .unavailable
    }
    
    static func mayRead(denied: Bool, reason: Reason) -> Bool { !denied || reason == .manual }
    
    private static func readToken() -> TokenResult {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "Claude Code-credentials",
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        let result = classify(status: status, data: item as? Data)
        if result == .denied { UserDefaults.standard.set(true, forKey: deniedKey) }
        else if status == errSecSuccess { UserDefaults.standard.removeObject(forKey: deniedKey) }
        return result
    }
    
    private static func usableToken(_ reason: Reason) -> String? {
        guard mayRead(denied: UserDefaults.standard.bool(forKey: deniedKey), reason: reason) else { return nil }
        var result = readToken()
        if result == .expired && reason != .background {
            let last = UserDefaults.standard.object(forKey: ClaudeTokenPing.lastKey) as? Date
            if ClaudeTokenPing.allowed(enabled: ClaudeTokenPing.isEnabled, last: last, now: Date()) {
                UserDefaults.standard.set(Date(), forKey: ClaudeTokenPing.lastKey)
                if ClaudeTokenPing.run() { result = readToken() }
            }
        }
        if case .ok(let token) = result { return token }
        return nil
    }
    
    /// Calls back on the main queue with nil on any failure so the caller keeps its snapshot.
    static func fetch(using session: URLSession, reason: Reason, completion: @escaping (ClaudeUsage?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            guard isEnabled, let token = usableToken(reason) else { return DispatchQueue.main.async { completion(nil) } }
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
