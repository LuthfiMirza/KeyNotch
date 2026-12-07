import Foundation
import Security

/// Optional live Claude limits. Reads the OAuth access token that Claude Code itself stored in the
/// Keychain and asks Anthropic's usage endpoint, the same numbers the Claude app shows.
/// The token stays in memory for one request: never logged, never written, never refreshed here.
/// Only the refresh button may make macOS show a Keychain dialog; every other read gives up silently.
enum ClaudeLiveUsage {
    static let prefKey = "keynotch_claude_live_usage"
    /// Off until the user turns it on
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: prefKey) }
    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    
    /// Pulls the access token out of the credentials JSON. Expired tokens are rejected.
    static func token(fromCredentials data: Data, now: Date = Date()) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let oauth = root["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String, !token.isEmpty else { return nil }
        if let expires = (oauth["expiresAt"] as? NSNumber)?.doubleValue, expires / 1000 <= now.timeIntervalSince1970 { return nil }
        return token
    }
    
    /// Who asked: only the AI tab and the refresh button may spend quota; only the button may show a dialog
    enum Reason { case background, tab, manual }
    enum TokenResult: Equatable { case ok(String), expired, needsPermission, unavailable }
    
    static func mayPrompt(_ reason: Reason) -> Bool { reason == .manual }
    
    static func classify(status: OSStatus, data: Data?, now: Date = Date()) -> TokenResult {
        // Denied, dismissed, or a dialog was needed while dialogs were switched off
        if [errSecUserCanceled, errSecAuthFailed, errSecInteractionNotAllowed, errSecInteractionRequired].contains(status) {
            return .needsPermission
        }
        guard status == errSecSuccess, let data = data else { return .unavailable }
        if let token = token(fromCredentials: data, now: now) { return .ok(token) }
        // A readable token that is only too old can be renewed by Claude Code
        return token(fromCredentials: data, now: .distantPast) != nil ? .expired : .unavailable
    }
    
    /// The dialog switch is process wide, so reads must not overlap
    private static let keychainLock = NSLock()
    
    /// Claude Code keeps its login in the file-based login keychain, where `kSecUseAuthenticationUI` does not
    /// stop the access dialog. `SecKeychainSetUserInteractionAllowed` (deprecated, no replacement) does.
    static func copyItem(_ query: [String: Any], allowPrompt: Bool) -> (status: OSStatus, data: Data?) {
        keychainLock.lock()
        defer { keychainLock.unlock() }
        var wasAllowed: DarwinBoolean = true
        SecKeychainGetUserInteractionAllowed(&wasAllowed)
        let switched = SecKeychainSetUserInteractionAllowed(allowPrompt)
        // Fail closed: never read silently if the dialog could not be switched off
        guard allowPrompt || switched == errSecSuccess else { return (errSecInteractionNotAllowed, nil) }
        defer { SecKeychainSetUserInteractionAllowed(wasAllowed.boolValue) }
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        return (status, item as? Data)
    }
    
    private static func readToken(allowPrompt: Bool) -> TokenResult {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "Claude Code-credentials",
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        let read = copyItem(query, allowPrompt: allowPrompt)
        return classify(status: read.status, data: read.data)
    }
    
    private static func usableToken(_ reason: Reason) -> TokenResult {
        var result = readToken(allowPrompt: mayPrompt(reason))
        if result == .expired && reason != .background {
            let last = UserDefaults.standard.object(forKey: ClaudeTokenPing.lastKey) as? Date
            if ClaudeTokenPing.allowed(enabled: ClaudeTokenPing.isEnabled, last: last, now: Date()) {
                UserDefaults.standard.set(Date(), forKey: ClaudeTokenPing.lastKey)
                if ClaudeTokenPing.run() { result = readToken(allowPrompt: mayPrompt(reason)) }
            }
        }
        return result
    }
    
    /// Calls back on the main queue with nil usage on any failure so the caller keeps its snapshot.
    static func fetch(using session: URLSession, reason: Reason,
                      completion: @escaping (_ usage: ClaudeUsage?, _ needsPermission: Bool) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let result = isEnabled ? usableToken(reason) : .unavailable
            guard case .ok(let token) = result else {
                return DispatchQueue.main.async { completion(nil, result == .needsPermission) }
            }
            var request = URLRequest(url: endpoint)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
            session.dataTask(with: request) { data, response, _ in
                let ok = (response as? HTTPURLResponse)?.statusCode == 200
                let usage = ok ? data.flatMap { ClaudeUsage.parseLive($0) } : nil
                DispatchQueue.main.async { completion(usage, false) }
            }.resume()
        }
    }
}
