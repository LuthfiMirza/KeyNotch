import Cocoa
import Combine

/// Where the notch lives when more than one display is connected.
enum NotchPlacement: Equatable {
    /// The display with a physical notch, otherwise the menu-bar display
    case automatic
    /// The display that holds the menu bar (System Settings > Displays > main display)
    case primary
    /// Whichever display the pointer is on; moves when the pointer crosses to another display
    case followCursor
    /// One chosen display, by its stable UUID; falls back to automatic while it is unplugged
    case display(String)

    init(stored: String?) {
        switch stored {
        case "primary": self = .primary
        case "cursor": self = .followCursor
        case let value? where value.hasPrefix("display:"): self = .display(String(value.dropFirst(8)))
        default: self = .automatic
        }
    }

    var stored: String {
        switch self {
        case .automatic: return "auto"
        case .primary: return "primary"
        case .followCursor: return "cursor"
        case .display(let id): return "display:\(id)"
        }
    }

    /// What `pick` needs to know about one display.
    struct Candidate: Equatable {
        let id: String
        let hasNotch: Bool
    }

    /// Index into `screens` (whose first element is the menu-bar display), or nil when there are none.
    static func pick(_ placement: NotchPlacement, screens: [Candidate], cursor: Int?) -> Int? {
        guard !screens.isEmpty else { return nil }
        let automatic = screens.firstIndex(where: \.hasNotch) ?? 0
        switch placement {
        case .automatic: return automatic
        case .primary: return 0
        case .followCursor: return cursor.flatMap { screens.indices.contains($0) ? $0 : nil } ?? automatic
        case .display(let id): return screens.firstIndex { $0.id == id } ?? automatic
        }
    }
}

/// The single source of truth for which NSScreen the notch, its metrics and the characters use.
final class NotchScreen: ObservableObject {
    static let shared = NotchScreen()
    private static let key = "keynotch_display_placement"

    @Published var placement: NotchPlacement {
        didSet {
            UserDefaults.standard.set(placement.stored, forKey: Self.key)
            refresh()
        }
    }
    /// Connected displays for the settings picker, refreshed on display changes
    @Published private(set) var displays: [(id: String, name: String)] = []
    /// Bumped whenever the chosen screen changes, so the window and metrics follow
    let moved = PassthroughSubject<Void, Never>()

    private var cursorScreenID: String?
    private var lastID: String?
    private var observer: AnyCancellable?

    private init() {
        placement = NotchPlacement(stored: UserDefaults.standard.string(forKey: Self.key))
        observer = NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
        refresh()
    }

    static func id(of screen: NSScreen) -> String {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue(),
              let text = CFUUIDCreateString(nil, uuid) as String? else { return screen.localizedName }
        return text
    }

    private static func hasNotch(_ screen: NSScreen) -> Bool {
        if #available(macOS 12.0, *) {
            return screen.safeAreaInsets.top > 0 || screen.auxiliaryTopLeftArea != nil
        }
        return false
    }

    var current: NSScreen? {
        let screens = NSScreen.screens
        let candidates = screens.map { NotchPlacement.Candidate(id: Self.id(of: $0), hasNotch: Self.hasNotch($0)) }
        let cursor = cursorScreenID.flatMap { id in candidates.firstIndex { $0.id == id } }
        return NotchPlacement.pick(placement, screens: candidates, cursor: cursor).map { screens[$0] }
    }

    /// Called from the existing mouse monitor; only does work when the pointer changes display.
    func cursorMoved(to location: NSPoint) {
        guard placement == .followCursor,
              let screen = NSScreen.screens.first(where: { NSMouseInRect(location, $0.frame, false) }) else { return }
        let id = Self.id(of: screen)
        guard id != cursorScreenID else { return }
        cursorScreenID = id
        refresh()
    }

    func refresh() {
        displays = NSScreen.screens.map { (Self.id(of: $0), $0.localizedName) }
        let id = current.map(Self.id(of:))
        if id != lastID {
            lastID = id
            moved.send()
        }
    }
}
