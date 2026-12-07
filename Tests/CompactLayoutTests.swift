import Foundation

@main
struct CompactLayoutTests {
    static func main() {
        check("dua karakter + internet", characters: 2, wideRight: true, expected: (64, 84, 260))
        check("dua karakter", characters: 2, expected: (64, 48, 220))
        check("satu karakter", characters: 1, expected: (48, 48, 210))
        check("timer", characters: 2, timer: true, expected: (68, 48, 228))
        check("badge sholat/buka puasa atau ticker", wideRight: true, expected: (48, 84, 260))
        check("tanpa widget", expected: (48, 48, 210))
        check("notch fisik", notchWidth: 188, physical: true, characters: 2, wideRight: true, expected: (64, 84, 188))
        check("lebar minimum", notchWidth: 280, wideRight: true, expected: (48, 84, 280))
        print("8 kasus layout notch ringkas lulus")
    }

    private static func check(_ name: String, notchWidth: CGFloat = 210, physical: Bool = false,
                              characters: Int = 0, timer: Bool = false, wideRight: Bool = false,
                              expected: (CGFloat, CGFloat, CGFloat)) {
        let layout = CompactLayout(notchWidth: notchWidth, hasPhysicalNotch: physical, showsTimer: timer,
                                   characterCount: characters, hasWideRight: wideRight)
        assert((layout.left, layout.right, layout.width) == expected, name)
        if !physical {
            let side = max(layout.left, layout.right) + CompactLayout.edgePadding
            assert(layout.width / 2 - side - CompactLayout.clockWidth / 2 >= CompactLayout.minimumGap, name)
        }
    }
}
