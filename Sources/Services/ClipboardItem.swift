import Foundation

public struct ClipboardItem: Identifiable, Codable, Equatable {
    public var id: UUID
    public let content: String
    public let timestamp: Date
    public let isHexColor: Bool
    public let colorHex: String?
    /// Pinned items stay at the top, survive "Hapus" and are never dropped by the history limit.
    public var isPinned: Bool

    public init(id: UUID = UUID(), content: String, timestamp: Date = Date(), isPinned: Bool = false) {
        self.id = id
        self.content = content
        self.timestamp = timestamp
        self.isPinned = isPinned

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if ClipboardItem.isValidHex(trimmed) {
            self.isHexColor = true
            self.colorHex = trimmed
        } else {
            self.isHexColor = false
            self.colorHex = nil
        }
    }

    /// History saved before pinning existed has no `isPinned` key: it loads as unpinned.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        content = try c.decode(String.self, forKey: .content)
        timestamp = try c.decode(Date.self, forKey: .timestamp)
        isHexColor = try c.decode(Bool.self, forKey: .isHexColor)
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex)
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
    }

    private static func isValidHex(_ str: String) -> Bool {
        let pattern = "^#?([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3}|[0-9A-Fa-f]{8})$"
        return str.range(of: pattern, options: .regularExpression) != nil
    }

    /// The pin is part of equality so a pin toggle redraws the row.
    public static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.id == rhs.id && lhs.isPinned == rhs.isPinned
    }
}
