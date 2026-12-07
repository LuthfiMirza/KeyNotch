import SwiftUI
import AppKit

public struct AIUsageTabView: View {
    @ObservedObject var ai = AIUsageService.shared
    @ObservedObject var agents = AgentStatusService.shared
    @State private var detail: PetKind? = nil
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                card {
                    header(.claude, "Claude", PetMoods.claude(), ai.claudeFiveHour, ai.claude?.quotas.first { $0.id == "claude_five_hour" })
                    claudeRows
                }
                card {
                    header(.codex, "Codex", PetMoods.codex(), ai.codexFiveHour, codexQuotas.first { $0.id == "session" })
                    codexRows
                }
            }
            .frame(height: 166)
            
            HStack(spacing: 10) {
                if agents.waitingCount > 0 { waitingPill }
                if ai.claudeNeedsPermission {
                    Text("Butuh izin Keychain: tekan ⟳, pilih Always Allow")
                        .font(.system(size: 10, weight: .semibold)).foregroundColor(.orange)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .help("Tanpa izin, angka Claude diambil dari status line.")
                } else {
                    Text(updated).font(.system(size: 10)).foregroundColor(.gray)
                }
                Spacer()
                smallButton("arrow.clockwise", help: "Muat ulang") { ai.refresh(force: true, reason: .manual) }
                smallButton("safari", help: "Buka dashboard 9router") { ai.openDashboard() }
            }
            .padding(.horizontal, 4)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .onAppear { ai.refresh(reason: .tab) }
    }
    
    /// Only opens the app; approving a request is always done by the user inside Claude
    private var waitingPill: some View {
        Button {
            agents.openClaude()
        } label: {
            let since = agents.oldestWaiting.map { Self.age($0) } ?? ""
            Text("\(agents.waitingCount) sesi butuh kamu\(since.isEmpty ? "" : " · \(since)")")
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.orange.opacity(0.28)))
                .foregroundColor(.orange)
        }
        .buttonStyle(.plain)
        .help("Buka Claude")
    }
    
    private static func age(_ date: Date) -> String {
        let m = Int(Date().timeIntervalSince(date) / 60)
        return m < 1 ? "baru saja" : "\(m) mnt"
    }
    
    private func header(_ kind: PetKind, _ name: String, _ mood: PetMood, _ left: Double?, _ fiveHour: AIQuota?) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            PetView(kind: kind, mood: mood, lively: true).frame(width: 52, height: 39)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 12, weight: .bold))
                Text(detail == kind ? resetCountdown(fiveHour) : PetMoods.line(mood, remaining: left))
                    .font(.system(size: 10)).foregroundColor(.gray)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 4)
        .contentShape(Rectangle())
        .onTapGesture { detail = detail == kind ? nil : kind }
    }
    
    @ViewBuilder private var claudeRows: some View {
        if let claude = ai.claude {
            if claude.quotas.isEmpty { note("Limit sudah reset. Menunggu data baru.") }
            ForEach(claude.quotas) { quotaRow($0) }
            let minutes = Int(Date().timeIntervalSince(claude.updatedAt) / 60)
            if minutes >= 5 { note("Data \(minutes) mnt lalu. Angka baru muncul saat Claude Code membalas.") }
        } else {
            note("Muncul setelah Claude Code di terminal membalas.")
        }
    }
    
    @ViewBuilder private var codexRows: some View {
        switch ai.quotaState {
        case .idle, .loading:
            note("Memuat kuota…")
        case .needsLogin:
            note("Login sekali ke 9router.")
            Button("Hubungkan 9router") { ai.openLogin() }.font(.system(size: 11))
        case .unavailable(let reason):
            note(reason)
        case .ready(let quotas):
            ForEach(quotas) { quotaRow($0) }
        }
    }
    
    private var codexQuotas: [AIQuota] {
        if case .ready(let quotas) = ai.quotaState { return quotas }
        return []
    }
    
    private func quotaRow(_ quota: AIQuota) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(quota.label)
                Spacer()
                Text("sisa \(Int(quota.remainingPercent.rounded()))%").fontWeight(.semibold)
            }
            .font(.system(size: 11))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.15))
                    Capsule().fill(color(for: quota.remainingPercent))
                        .frame(width: geo.size.width * CGFloat(quota.remainingPercent / 100))
                }
            }
            .frame(height: 5)
            if let reset = quota.resetAt {
                Text("reset \(Self.resetFormat.string(from: reset))").font(.system(size: 9)).foregroundColor(.gray)
            }
        }
    }
    
    private func resetCountdown(_ quota: AIQuota?) -> String {
        guard let reset = quota?.resetAt, reset > Date() else { return "Waktu reset belum ada" }
        let minutes = Int(reset.timeIntervalSinceNow / 60)
        return "Reset \(minutes / 60)j \(minutes % 60)m lagi"
    }
    
    private var updated: String {
        var parts: [String] = []
        if let at = ai.claude?.updatedAt { parts.append("Claude \(stamp(at))") }
        if let at = ai.quotaUpdatedAt { parts.append("Codex \(stamp(at))") }
        return parts.isEmpty ? "Belum ada data" : "Data per: " + parts.joined(separator: " · ")
    }
    
    private func stamp(_ date: Date) -> String {
        (Calendar.current.isDateInToday(date) ? Self.clock : Self.resetFormat).string(from: date)
    }
    
    private func color(for remaining: Double) -> Color {
        remaining < 20 ? .red : (remaining < 50 ? .orange : .green)
    }
    
    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) { content() }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 11)).foregroundColor(.gray)
    }
    
    private func smallButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 11))
                .frame(width: 24, height: 24)
                .background(Color.white.opacity(0.1))
                .clipShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
        .help(help)
    }
    
    private static let clock: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()
    
    private static let resetFormat: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "id_ID"); f.dateFormat = "EEE HH:mm"; return f
    }()
}
