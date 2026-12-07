import Foundation
import Security

/// Run with Tests/claude-keychain.sh. Never touches the real Claude Code item: the only item read is
/// a fixture in a throwaway keychain whose path is the first argument.
@main
struct ClaudeKeychainTests {
    static var count = 0
    static func check(_ ok: Bool, _ name: String) {
        guard ok else { print("GAGAL: \(name)"); exit(1) }
        count += 1
    }

    static func main() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        func credentials(expiresIn: TimeInterval) -> Data {
            Data("{\"claudeAiOauth\":{\"accessToken\":\"fake\",\"expiresAt\":\(Int((1_000_000 + expiresIn) * 1000))}}".utf8)
        }

        UserDefaults.standard.removeObject(forKey: ClaudeLiveUsage.prefKey)
        check(!ClaudeLiveUsage.isEnabled, "bawaan mati")
        UserDefaults.standard.set(true, forKey: ClaudeLiveUsage.prefKey)
        check(ClaudeLiveUsage.isEnabled, "bisa dinyalakan")
        UserDefaults.standard.removeObject(forKey: ClaudeLiveUsage.prefKey)

        check(!ClaudeLiveUsage.mayPrompt(.background), "latar belakang tanpa dialog")
        check(!ClaudeLiveUsage.mayPrompt(.tab), "tab tanpa dialog")
        check(ClaudeLiveUsage.mayPrompt(.manual), "muat ulang boleh dialog")

        for status in [errSecInteractionNotAllowed, errSecInteractionRequired, errSecAuthFailed, errSecUserCanceled] {
            check(ClaudeLiveUsage.classify(status: status, data: nil) == .needsPermission, "butuh izin \(status)")
        }
        check(ClaudeLiveUsage.classify(status: errSecItemNotFound, data: nil) == .unavailable, "tidak ada item")
        check(ClaudeLiveUsage.classify(status: errSecSuccess, data: credentials(expiresIn: 60), now: now) == .ok("fake"), "token berlaku")
        check(ClaudeLiveUsage.classify(status: errSecSuccess, data: credentials(expiresIn: -60), now: now) == .expired, "token kedaluwarsa")
        check(ClaudeLiveUsage.classify(status: errSecSuccess, data: Data("{}".utf8), now: now) == .unavailable, "isi tidak dikenal")

        let off = HealthEvaluator.liveUsage(enabled: false, keychainItem: true, needsPermission: true, lastSuccess: nil, now: now)
        check(off.level == .installed, "kesehatan: mati")
        let ask = HealthEvaluator.liveUsage(enabled: true, keychainItem: true, needsPermission: true, lastSuccess: now, now: now)
        check(ask.level == .attention && ask.detail.contains("muat ulang"), "kesehatan: butuh izin")

        // Real keychain behaviour: an item no app is trusted for must fail at once instead of asking
        var keychain: SecKeychain?
        check(CommandLine.arguments.count > 1 && SecKeychainOpen(CommandLine.arguments[1], &keychain) == errSecSuccess, "keychain uji")
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "keynotch-test-item",
                                    kSecMatchSearchList as String: [keychain!],
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var before: DarwinBoolean = false
        SecKeychainGetUserInteractionAllowed(&before)
        let started = Date()
        let read = ClaudeLiveUsage.copyItem(query, allowPrompt: false)
        print("status baca senyap: \(read.status)")
        check(read.data == nil && ClaudeLiveUsage.classify(status: read.status, data: read.data) == .needsPermission, "baca senyap ditolak")
        check(Date().timeIntervalSince(started) < 3, "tanpa menunggu dialog")
        var after: DarwinBoolean = false
        SecKeychainGetUserInteractionAllowed(&after)
        check(before.boolValue == after.boolValue, "setelan dialog dipulihkan")

        print("\(count) pemeriksaan Keychain Claude lulus")
    }
}
