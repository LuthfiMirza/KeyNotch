import Foundation

/// Maps what is actually known to a pet mood and a short line
enum PetMoods {
    static func claude() -> PetMood {
        let ai = AIUsageService.shared
        let activity = AgentStatusService.shared.claude
        if activity == .permission { return .permission }
        if activity == .done || ai.claudeCelebrating { return .happy }
        if activity == .working { return .working }
        if let left = ai.claudeFiveHour, left < 20 { return .tired }
        return activity == .sleeping ? .sleeping : .idle
    }
    
    static func codex() -> PetMood {
        let ai = AIUsageService.shared
        if ai.codexCelebrating { return .happy }
        guard let left = ai.codexFiveHour else { return .sleeping }
        return left < 20 ? .tired : .idle
    }
    
    static func line(_ mood: PetMood, remaining: Double?) -> String {
        switch mood {
        case .permission: return "Butuh izin kamu!"
        case .working: return "Lagi ngerjain…"
        case .happy: return "Yeay, beres!"
        case .tired: return "Hampir habis…"
        case .sleeping: return "Zzz…"
        case .idle:
            guard let left = remaining else { return "Siap bantu" }
            return left > 50 ? "Masih segar!" : "Hemat-hemat ya"
        }
    }
}
