// Small, static sprites used in the compact notch and Settings.
// ponytail: Shared 12×20 art suffices until the detailed poses and preview in Tahap 2.
enum SpriteArt {
    static func smallRows(for kind: CharacterKind) -> [String] {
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
            "G": profile.glasses ? .init(0.478, 0.353, 0.290) : face,
            "w": profile.watch ? .init(0.753, 0.769, 0.800) : face,
            "B": top.base, "s": top.accent, "J": .init(0.435, 0.608, 0.788),
            "P": .init(0.15), "S": .init(0.95), "Z": .init(0.33), "m": .init(0.62, 0.32, 0.33),
        ]
    }

    private static let hijabRows = [
        "....HHHH....", "...HHHHHH...", "..HHHHHHHH..", "..HHFFFFHH..", "..HGkFFkGH..", "..HHFFFFHH..",
        "..HHHHHHHH..", ".HHHHHHHHHH.", ".HHBBBBBBHH.", "..BBsBBsBB..", ".wBBBBBBBBF.", "..BBsBBsBB..",
        "..JJJJJJJJ..", "..JJJJJJJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..",
        "..SSS..SSS..", "..ZZZ..ZZZ..",
    ]
    private static let shortHairRows = [
        "...HHHHHH...", "..HHHHHHHH..", "..HHHHHHHH..", "..HFFFFFFH..", "..FGkFFkGF..", "..FFFFFFFF..",
        "...FFFFFF...", "....FFFF....", "..BBBBBBBB..", ".BBBBsBBBBB.", ".BBBBsBBBBB.", ".FBBBBBBBBF.",
        ".wBBBBBBBBF.", "..PPPPPPPP..", "..PPPPPPPP..", "..PPP..PPP..", "..PPP..PPP..", "..PPP..PPP..",
        "..ZZZ..ZZZ..", "..ZZZ..ZZZ..",
    ]
    private static let longHairRows = [
        "....HHHH....", "...HHHHHH...", "..HHHHHHHH..", ".HHFFFFFFHH.", ".HHGkFFkGHH.", ".HHFFFFFFHH.",
        ".HHHFFFFHHH.", ".HHHFFFFHHH.", ".HHBBBBBBHH.", ".HHBsBBsBHH.", ".HHBBBBBBHH.", ".FBBBBBBBBF.",
        ".wBBsBBsBBF.", "..JJJJJJJJ..", "..JJJJJJJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..", "..JJJ..JJJ..",
        "..SSS..SSS..", "..ZZZ..ZZZ..",
    ]
    private static let catRows = [
        "..H......H..", "..HH....HH..", "..HFH..HFH..", "..HFAAAAFH..", "..AAAAAAAA..", ".AGkAAAAkGA.",
        ".AAAAAAAAAA.", ".AAAAmmAAAA.", "..AAAAAAAA..", "...BBBBBB...", "..BBsBBsBB..", "..BBBBBBBB..",
        "..wBBBBBBA.H", "..ABBBBBBA.H", "..HHHHHHHH.H", "..HHHHHHHHH.", "..HHH..HHH..", "..HHH..HHH..",
        "..AAA..AAA..", "............",
    ]
}
