import Foundation

public enum CharacterKind: String, Codable, CaseIterable {
    case hijab, shortHair, longHair, cat
}

public struct CharacterProfile: Codable, Equatable, Identifiable {
    public let id: UUID
    var name: String
    var kind: CharacterKind
    var primary: Int
    var skin: Int
    var top: Int
    var glasses: Bool
    var watch: Bool
    var onDesktop: Bool

    struct Appearance: Equatable {
        let kind: CharacterKind
        let primary: Int
        let skin: Int
        let top: Int
        let glasses: Bool
        let watch: Bool
    }

    var appearance: Appearance {
        Appearance(kind: kind, primary: primary, skin: skin, top: top, glasses: glasses, watch: watch)
    }

    init(id: UUID = UUID(), name: String = "Karakter", kind: CharacterKind = .shortHair,
         primary: Int = 0, skin: Int = 0, top: Int = 4, glasses: Bool = false,
         watch: Bool = false, onDesktop: Bool = true) {
        self.id = id
        self.name = String(name.prefix(12))
        self.kind = kind
        self.primary = primary
        self.skin = skin
        self.top = top
        self.glasses = glasses
        self.watch = watch
        self.onDesktop = onDesktop
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try fields.decodeIfPresent(CharacterKind.self, forKey: .kind) ?? .shortHair
        try self.init(
            id: fields.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            name: fields.decodeIfPresent(String.self, forKey: .name) ?? "Karakter",
            kind: kind,
            primary: fields.decodeIfPresent(Int.self, forKey: .primary) ?? 0,
            skin: fields.decodeIfPresent(Int.self, forKey: .skin) ?? 0,
            top: fields.decodeIfPresent(Int.self, forKey: .top) ?? (kind == .shortHair ? 4 : 0),
            glasses: fields.decodeIfPresent(Bool.self, forKey: .glasses) ?? false,
            watch: fields.decodeIfPresent(Bool.self, forKey: .watch) ?? false,
            onDesktop: fields.decodeIfPresent(Bool.self, forKey: .onDesktop) ?? true
        )
    }
}

struct CharacterRoster: Codable, Equatable {
    static let storageKey = "keynotch_characters"
    static let maxCharacters = 4
    static let maxNotchCharacters = 2

    let version: Int
    private(set) var characters: [CharacterProfile]
    private(set) var notchPair: [UUID]

    private init(characters: [CharacterProfile], notchPair: [UUID]) {
        version = 1
        var ids = Set<UUID>()
        self.characters = Array(characters.filter { ids.insert($0.id).inserted }.prefix(Self.maxCharacters))
        let validIDs = Set(self.characters.map(\.id))
        var seen = Set<UUID>()
        self.notchPair = Array(notchPair.filter { validIDs.contains($0) && seen.insert($0).inserted }
            .prefix(Self.maxNotchCharacters))
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let version = try fields.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard version == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: fields, debugDescription: "Unsupported roster version")
        }
        let characters = try fields.decodeIfPresent([CharacterProfile].self, forKey: .characters) ?? []
        guard !characters.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .characters, in: fields, debugDescription: "Empty character roster")
        }
        self.init(characters: characters, notchPair: try fields.decodeIfPresent([UUID].self, forKey: .notchPair) ?? [])
    }

    func compactCharacters(enabled: Bool) -> [CharacterProfile] {
        guard enabled else { return [] }
        return notchPair.compactMap { id in characters.first { $0.id == id } }
    }

    var scenePerformers: [CharacterProfile] {
        let selected = compactCharacters(enabled: true)
        return selected.isEmpty ? Array(characters.prefix(2)) : selected
    }

    @discardableResult
    mutating func add() -> UUID? {
        guard characters.count < Self.maxCharacters else { return nil }
        let profile = CharacterProfile()
        characters.append(profile)
        return profile.id
    }

    mutating func update(_ id: UUID, _ edit: (inout CharacterProfile) -> Void) {
        guard let index = characters.firstIndex(where: { $0.id == id }) else { return }
        edit(&characters[index])
        characters[index].name = String(characters[index].name.prefix(12))
    }

    mutating func remove(_ id: UUID) {
        guard characters.count > 1 else { return }
        characters.removeAll { $0.id == id }
        notchPair.removeAll { $0 == id }
    }

    mutating func setOnNotch(_ id: UUID, _ enabled: Bool) {
        if enabled {
            guard notchPair.count < Self.maxNotchCharacters, !notchPair.contains(id),
                  characters.contains(where: { $0.id == id }) else { return }
            notchPair.append(id)
        } else {
            notchPair.removeAll { $0 == id }
        }
    }

    static func load(from defaults: UserDefaults) -> Self {
        let decoder = JSONDecoder()
        if let stored = defaults.object(forKey: storageKey) {
            return (stored as? Data).flatMap { try? decoder.decode(Self.self, from: $0) } ?? migrated(LegacyCoupleStyle())
        }
        let style = defaults.data(forKey: "keynotch_couple_style")
            .flatMap { try? decoder.decode(LegacyCoupleStyle.self, from: $0) } ?? LegacyCoupleStyle()
        let roster = migrated(style)
        roster.save(to: defaults)
        return roster
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    private static func migrated(_ style: LegacyCoupleStyle) -> Self {
        let top = CharacterPalette.index(style.top ?? 0, count: CharacterPalette.legacyTopCount)
        let dia = CharacterProfile(name: "Dia", kind: .hijab, primary: style.hijab ?? 0,
                                   skin: style.girlSkin ?? 0, top: top, glasses: style.glasses ?? true)
        let polo = CharacterPalette.index(style.shirt ?? 0, count: CharacterPalette.legacyShirtCount)
        let aku = CharacterProfile(name: "Aku", primary: style.hair ?? 0, skin: style.boySkin ?? 0,
                                   top: CharacterPalette.legacyTopCount + polo, watch: style.watch ?? true)
        return Self(characters: [dia, aku], notchPair: [dia.id, aku.id])
    }
}

private struct LegacyCoupleStyle: Decodable {
    var hijab: Int? = nil
    var girlSkin: Int? = nil
    var top: Int? = nil
    var glasses: Bool? = nil
    var hair: Int? = nil
    var boySkin: Int? = nil
    var shirt: Int? = nil
    var watch: Bool? = nil
}

struct CharacterColor {
    let red: Double
    let green: Double
    let blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init(_ white: Double) { self.init(white, white, white) }
}

enum CharacterPalette {
    static let skins: [CharacterColor] = [
        .init(0.922, 0.749, 0.620), .init(0.960, 0.800, 0.680),
        .init(0.851, 0.635, 0.478), .init(0.620, 0.430, 0.320),
    ]
    private static let hijabs: [CharacterColor] = [
        .init(0.847, 0.706, 0.737), .init(0.930, 0.890, 0.810),
        .init(0.25), .init(0.20, 0.27, 0.50), .init(0.55, 0.70, 0.58), .init(0.66, 0.52, 0.70),
    ]
    private static let hairs: [CharacterColor] = [
        .init(0.235, 0.215, 0.260), .init(0.320, 0.215, 0.140),
        .init(0.520, 0.320, 0.170), .init(0.650, 0.650, 0.670),
    ]
    private static let furs: [CharacterColor] = [
        .init(0.91, 0.69, 0.43), .init(0.92, 0.88, 0.80), .init(0.44, 0.43, 0.48), .init(0.22, 0.20, 0.22),
    ]
    private static let legacyTops: [(base: CharacterColor, accent: CharacterColor)] = [
        (.init(0.612, 0.765, 0.910), .init(0.910, 0.604, 0.627)),
        (.init(0.940, 0.600, 0.480), .init(0.176, 0.294, 0.231)),
        (.init(0.690, 0.800, 0.650), .init(0.930, 0.930, 0.900)),
        (.init(0.760, 0.700, 0.880), .init(0.950, 0.800, 0.850)),
    ]
    private static let legacyShirts: [CharacterColor] = [
        .init(0.165, 0.208, 0.400), .init(0.140, 0.300, 0.220),
        .init(0.23), .init(0.480, 0.150, 0.180), .init(0.88),
    ]
    static let legacyTopCount = legacyTops.count
    static let legacyShirtCount = legacyShirts.count
    static let tops = legacyTops + legacyShirts.map { (base: $0, accent: $0) }

    static func primary(for kind: CharacterKind) -> [CharacterColor] {
        switch kind {
        case .hijab: return hijabs
        case .shortHair, .longHair: return hairs
        case .cat: return furs
        }
    }

    static func index(_ value: Int, count: Int) -> Int {
        min(max(value, 0), count - 1)
    }
}
