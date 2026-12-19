import Foundation

/// Pure list rules for the clipboard history: what to show for a search, and how pins and the limit interact.
enum ClipboardList {
    /// Pinned items first, then the rest, each group in its stored order; filtered by `query` when it is not blank.
    static func visible(_ items: [ClipboardItem], query: String) -> [ClipboardItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = needle.isEmpty ? items : items.filter {
            $0.content.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        return matches.filter(\.isPinned) + matches.filter { !$0.isPinned }
    }

    /// Puts `item` first. A repeat of earlier text replaces it and keeps its pin. Past `limit`, the oldest
    /// unpinned items go first; pinned items are never dropped, even if they alone exceed the limit.
    static func inserting(_ item: ClipboardItem, into history: [ClipboardItem], limit: Int) -> [ClipboardItem] {
        var next = item
        if history.contains(where: { $0.content == item.content && $0.isPinned }) { next.isPinned = true }
        var list = [next] + history.filter { $0.content != item.content }
        while list.count > limit, let drop = list.lastIndex(where: { !$0.isPinned }) {
            list.remove(at: drop)
        }
        return list
    }

    static func togglingPin(of id: UUID, in history: [ClipboardItem]) -> [ClipboardItem] {
        history.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.isPinned.toggle()
            return copy
        }
    }

    static func clearingUnpinned(_ history: [ClipboardItem]) -> [ClipboardItem] {
        history.filter(\.isPinned)
    }
}
