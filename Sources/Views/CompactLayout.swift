import Foundation

struct CompactLayout {
    static let edgePadding: CGFloat = 14
    static let minimumGap: CGFloat = 6
    static let peekLipWidth: CGFloat = 180
    // ponytail: Budget for the 15 pt HH:mm clock. Measure intrinsic width if its format becomes configurable.
    static let clockWidth: CGFloat = 52
    /// Width of the virtual notch while it carries a lyric line.
    static let lyricWidth: CGFloat = 400

    static func showsAgenda(hasEvent: Bool, meeting: Bool, transfer: Bool, privacy: Bool, music: Bool) -> Bool {
        hasEvent && !meeting && !transfer && !privacy && !music
    }

    let left: CGFloat
    let right: CGFloat
    let width: CGFloat

    init(notchWidth: CGFloat, hasPhysicalNotch: Bool, showsTimer: Bool, characterCount: Int, hasWideRight: Bool, showsAgenda: Bool = false, showsLyrics: Bool = false) {
        left = showsTimer ? 68 : (characterCount == 2 ? 64 : 48)
        if showsAgenda {
            let spaceBesideClock = notchWidth - left - Self.clockWidth - 2 * Self.edgePadding
            right = hasPhysicalNotch ? min(100, max(0, spaceBesideClock)) : 100
        } else {
            right = hasWideRight ? 84 : 48
        }
        let side = max(left, right) + Self.edgePadding
        let base = hasPhysicalNotch ? notchWidth : max(notchWidth, 2 * side + Self.clockWidth + 2 * Self.minimumGap)
        width = showsLyrics && !hasPhysicalNotch ? max(base, Self.lyricWidth) : base
    }
}
