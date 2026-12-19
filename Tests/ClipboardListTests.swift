import Foundation

@main
struct ClipboardListTests {
    static func item(_ text: String, pinned: Bool = false) -> ClipboardItem {
        ClipboardItem(content: text, isPinned: pinned)
    }

    static func main() {
        let a = item("alamat rumah"), b = item("Token API", pinned: true), c = item("https://example.com"), d = item("Catatan Rapat", pinned: true)
        let all = [a, b, c, d]

        // Pinned first, each group keeping its own order
        precondition(ClipboardList.visible(all, query: "").map(\.content) == ["Token API", "Catatan Rapat", "alamat rumah", "https://example.com"])

        // Search: case-insensitive, accent-insensitive, trimmed; pins still come first
        precondition(ClipboardList.visible(all, query: "  RAPAT ").map(\.content) == ["Catatan Rapat"])
        precondition(ClipboardList.visible(all, query: "a").map(\.content) == ["Token API", "Catatan Rapat", "alamat rumah", "https://example.com"])
        precondition(ClipboardList.visible([item("café")], query: "cafe").count == 1)
        precondition(ClipboardList.visible(all, query: "tidak ada").isEmpty)
        precondition(ClipboardList.visible(all, query: "   ").count == 4, "kueri kosong = semua")

        // New copy goes to the front; a repeat moves up and keeps its pin
        var history = [item("satu"), item("dua", pinned: true), item("tiga")]
        history = ClipboardList.inserting(item("empat"), into: history, limit: 30)
        precondition(history.map(\.content) == ["empat", "satu", "dua", "tiga"])
        history = ClipboardList.inserting(item("dua"), into: history, limit: 30)
        precondition(history.map(\.content) == ["dua", "empat", "satu", "tiga"])
        precondition(history[0].isPinned, "salinan ulang tetap tersemat")

        // The limit drops the oldest unpinned items, never a pinned one
        var long = [item("p1", pinned: true)] + (1...5).map { item("n\($0)") }
        long = ClipboardList.inserting(item("baru"), into: long, limit: 4)
        precondition(long.count == 4)
        precondition(long.contains { $0.content == "p1" } && long.contains { $0.content == "baru" })
        precondition(long.map(\.content) == ["baru", "p1", "n1", "n2"], "\(long.map(\.content))")

        // Pins alone may exceed the limit; nothing pinned is lost
        let pins = (1...5).map { item("pin\($0)", pinned: true) }
        precondition(ClipboardList.inserting(item("x"), into: pins, limit: 3).filter(\.isPinned).count == 5)

        // Toggle and clear keep identity; clearing keeps pins
        let toggled = ClipboardList.togglingPin(of: a.id, in: all)
        precondition(toggled.first { $0.id == a.id }!.isPinned && toggled.count == 4)
        precondition(!ClipboardList.togglingPin(of: b.id, in: all).first { $0.id == b.id }!.isPinned)
        precondition(ClipboardList.clearingUnpinned(all).map(\.content) == ["Token API", "Catatan Rapat"])

        // Old saved history (no isPinned key) still loads, unpinned
        let old = #"[{"id":"6B1D4D52-6B0B-4B0C-8F6B-1C0E6C8D2A11","content":"lama","timestamp":0,"isHexColor":false}]"#
        let decoded = try! JSONDecoder().decode([ClipboardItem].self, from: Data(old.utf8))
        precondition(decoded.count == 1 && !decoded[0].isPinned && decoded[0].content == "lama")
        let round = try! JSONDecoder().decode([ClipboardItem].self, from: JSONEncoder().encode([b]))
        precondition(round[0].isPinned)

        print("ClipboardListTests passed")
    }
}
