// Small, static sprites used in the compact notch and Settings.
// ponytail: Shared 12×20 art suffices until the detailed poses and preview in Tahap 2.
enum SpriteArt {
    /// Size of one sprite: the 12×20 art doubled to 24×40, with a 2 pixel margin for spacing
    static let smallWidth = 28
    static let smallHeight = 44

    /// Art rows doubled with Scale2x, which rounds the stair steps instead of just enlarging them
    static func smallRows(for kind: CharacterKind) -> [String] {
        render(artRows(for: kind), face: kind == .cat ? "A" : "F")
    }

    /// Walking cycle, optionally with the whole head swapped for the app's own mascot head
    static func walkFrames(for profile: CharacterProfile, mascot: Bool = true) -> [[String]] {
        if !mascot {
            let art = artRows(for: profile.kind)
            let face: Character = profile.kind == .cat ? "A" : "F"
            let stand = render(art, face: face)
            return [stand, render(step(art, columns: 0..<6), face: face), stand, render(step(art, columns: 6..<12), face: face)]
        }
        var body = Array(artRows(for: profile.kind).dropFirst(mascotHead.count))
        // Hijab and long hair drape onto the shoulders; with the head swapped that becomes shirt
        if profile.kind == .hijab || profile.kind == .longHair {
            body = body.map { $0.replacingOccurrences(of: "H", with: "B") }
        }
        let art = mascotHead + body
        let stand = render(art, face: "M")
        return [stand, render(step(art, columns: 0..<6), face: "M"), stand, render(step(art, columns: 6..<12), face: "M")]
    }

    /// Lifts one leg by a pixel
    private static func step(_ art: [String], columns: Range<Int>) -> [String] {
        var grid = art.map { Array($0) }
        for y in 14..<grid.count {
            for x in columns { grid[y][x] = y + 1 < grid.count ? grid[y + 1][x] : "." }
        }
        return grid.map { String($0) }
    }

    private static let mascotHead = [
        "..MM....MM..", "..MMMMMMMM..", "..MMMMMMMM..", ".MMkMMMMkMM.",
        "MMMkMMMMkMMM", "MMMMMMMMMMMM", "..MMMMMMMM..", "..MMMMMMMM..",
    ]

    private static func render(_ source: [String], face: Character) -> [String] {
        // Glasses are removed here and redrawn below as thin frames at the doubled resolution
        let art = source.map { Array($0.map { $0 == "G" ? face : $0 }) }
        func at(_ x: Int, _ y: Int) -> Character {
            art.indices.contains(y) && art[y].indices.contains(x) ? art[y][x] : "."
        }
        let margin = [String(repeating: ".", count: smallWidth)]
        var rows = margin + margin
        for y in art.indices {
            var upper = "..", lower = ".."
            for x in art[y].indices {
                let p = at(x, y), up = at(x, y - 1), down = at(x, y + 1), left = at(x - 1, y), right = at(x + 1, y)
                if p == "k" || [up, down, left, right].contains("k") {   // eyes stay square
                    upper += "\(p)\(p)"
                    lower += "\(p)\(p)"
                    continue
                }
                upper.append(left == up && left != down && up != right ? up : p)
                upper.append(up == right && up != left && right != down ? right : p)
                lower.append(down == left && down != right && left != up ? left : p)
                lower.append(right == down && right != up && down != left ? down : p)
            }
            rows += [upper + "..", lower + ".."]
        }
        let doubled = (rows + margin + margin).map { Array($0) }
        // The mascot face has plain tall eyes: no highlight, glasses or mouth
        return (face == "M" ? doubled : detailed(doubled, art: art, face: face)).map { String($0) }
    }

    /// Eye highlights, glasses frames and a mouth, drawn only over face pixels
    private static func detailed(_ rows: [[Character]], art: [[Character]], face: Character) -> [[Character]] {
        var out = rows
        func paint(_ x: Int, _ y: Int, _ ch: Character) {
            if out.indices.contains(y), out[y].indices.contains(x), out[y][x] == face { out[y][x] = ch }
        }
        for (y, row) in art.enumerated() {
            let eyes = row.indices.filter { row[$0] == "k" }.map { 2 + $0 * 2 }
            guard eyes.count == 2 else { continue }
            let top = 2 + y * 2
            for (index, x) in eyes.enumerated() {
                out[top][x + 1] = "S"
                // Only the outer side is framed, otherwise the two lenses merge into a thick bar
                let outer = index == 0 ? x - 2 : x + 3
                for d in -1...2 { paint(outer, top + d, "G") }
                for d in (index == 0 ? -1...1 : 0...2) {
                    paint(x + d, top - 2, "G")
                    paint(x + d, top + 3, "G")
                }
            }
            for x in (eyes[0] + 2)..<eyes[1] { paint(x, top - 1, "G") }
            if face == "F" {
                paint(13, top + 3, "m")
                paint(14, top + 3, "m")
            }
        }
        return out
    }

    private static func artRows(for kind: CharacterKind) -> [String] {
        switch kind {
        case .hijab: return hijabRows
        case .shortHair: return shortHairRows
        case .longHair: return longHairRows
        case .cat: return catRows
        }
    }

    static func smallPalette(for profile: CharacterProfile) -> [Character: CharacterColor] {
        let primaryColors = CharacterPalette.primary(for: profile.kind)
        let primary = primaryColors[CharacterPalette.index(profile.primary, count: primaryColors.count)]
        let skins = CharacterPalette.skins
        let skin = skins[CharacterPalette.index(profile.skin, count: skins.count)]
        let tops = CharacterPalette.tops
        let top = tops[CharacterPalette.index(profile.top, count: tops.count)]
        let face = profile.kind == .cat ? primary : skin
        return [
            "H": primary, "F": skin, "A": face, "k": .init(0.13),
            "G": profile.glasses ? .init(0.640, 0.450, 0.440) : face,
            "w": profile.watch ? .init(0.753, 0.769, 0.800) : face,
            "B": top.base, "s": top.accent, "J": .init(0.435, 0.608, 0.788),
            "M": .init(0.94, 0.60, 0.48), "P": .init(0.27), "S": .init(0.95), "Z": .init(0.33), "m": .init(0.62, 0.32, 0.33),
        ]
    }

    private static let hijabRows = [
        "....HHHH....", "...HHHHHH...", "..HHHHHHHH..", "..HHFFFFHH..", "..HGkFFkGH..", "..HHGFFGHH..",
        "..HHHHHHHH..", ".HHHHHHHHHH.", ".HHBBBBBBHH.", "..BBsBBsBB..", ".wBBBBBBBBF.", "..BBsBBsBB..",
        "..JJJJJJJJ..", "..JJJJJJJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..",
        "..SSS..SSS..", "..ZZZ..ZZZ..",
    ]
    private static let shortHairRows = [
        "...HHHHHH...", "..HHHHHHHH..", "..HHHHHHHH..", "..HFFFFFFH..", "..FGkFFkGF..", "..FFGFFGFF..",
        "...FFFFFF...", "....FFFF....", "..BBBBBBBB..", ".BBBBsBBBBB.", ".BBBBsBBBBB.", ".FBBBBBBBBF.",
        ".wBBBBBBBBF.", "..PPPPPPPP..", "..PPPPPPPP..", "..PPP..PPP..", "..PPP..PPP..", "..PPP..PPP..",
        "..ZZZ..ZZZ..", "..ZZZ..ZZZ..",
    ]
    private static let longHairRows = [
        "....HHHH....", "...HHHHHH...", "..HHHHHHHH..", ".HHFFFFFFHH.", ".HHGkFFkGHH.", ".HHFGFFGFHH.",
        ".HHHFFFFHHH.", ".HHHFFFFHHH.", ".HHBBBBBBHH.", ".HHBsBBsBHH.", ".HHBBBBBBHH.", ".FBBBBBBBBF.",
        ".wBBsBBsBBF.", "..JJJJJJJJ..", "..JJJJJJJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..",
        "..SSS..SSS..", "..ZZZ..ZZZ..",
    ]
    private static let catRows = [
        "..H......H..", "..HH....HH..", "..HFH..HFH..", "..HFAAAAFH..", "..AAAAAAAA..", ".AGkAAAAkGA.",
        ".AAGAAAAGAA.", ".AAAAmmAAAA.", "..AAAAAAAA..", "...BBBBBB...", "..BBsBBsBB..", "..BBBBBBBB..",
        "..wBBBBBBA.H", "..ABBBBBBA.H", "..HHHHHHHH.H", "..HHHHHHHHH.", "..HHH..HHH..", "..HHH..HHH..",
        "..AAA..AAA..", "............",
    ]
}
