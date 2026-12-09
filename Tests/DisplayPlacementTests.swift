import Foundation
import CoreGraphics

@main
struct DisplayPlacementTests {
    static func main() {
        typealias C = NotchPlacement.Candidate
        let laptop = C(id: "built-in", hasNotch: true)
        let left = C(id: "dell", hasNotch: false)
        let right = C(id: "lg", hasNotch: false)

        // Stored values round-trip; unknown or missing falls back to automatic
        for p in [NotchPlacement.automatic, .primary, .followCursor, .display("lg")] {
            assert(NotchPlacement(stored: p.stored) == p, "simpan \(p)")
        }
        assert(NotchPlacement(stored: nil) == .automatic && NotchPlacement(stored: "aneh") == .automatic)

        // Automatic: the notch display wins, otherwise the menu-bar display (index 0)
        assert(NotchPlacement.pick(.automatic, screens: [left, laptop, right], cursor: nil) == 1)
        assert(NotchPlacement.pick(.automatic, screens: [left, right], cursor: nil) == 0, "docking, laptop tertutup")
        assert(NotchPlacement.pick(.primary, screens: [left, laptop], cursor: 1) == 0)

        // Follow cursor, with a stale index falling back to automatic
        assert(NotchPlacement.pick(.followCursor, screens: [left, laptop, right], cursor: 2) == 2)
        assert(NotchPlacement.pick(.followCursor, screens: [left, laptop], cursor: 5) == 1)
        assert(NotchPlacement.pick(.followCursor, screens: [left, laptop], cursor: nil) == 1)

        // A chosen display, and what happens while it is unplugged
        assert(NotchPlacement.pick(.display("lg"), screens: [left, laptop, right], cursor: nil) == 2)
        assert(NotchPlacement.pick(.display("lg"), screens: [left, laptop], cursor: nil) == 1, "tidak tersambung: otomatis")
        assert(NotchPlacement.pick(.display("lg"), screens: [], cursor: nil) == nil)

        // Full-screen coverage on the right display, in top-left global coordinates
        let main = CGRect(x: 0, y: 0, width: 1792, height: 1120)
        let external = CGRect(x: 1792, y: -200, width: 2560, height: 1440)
        assert(FullScreenMonitorService.covers([CGRect(x: 0, y: 0, width: 1792, height: 1120)], screen: main))
        assert(!FullScreenMonitorService.covers([CGRect(x: 0, y: 43, width: 1792, height: 987)], screen: main), "jendela besar biasa")
        assert(FullScreenMonitorService.covers([CGRect(x: 0, y: 0, width: 1792, height: 80),
                                                CGRect(x: 0, y: 80, width: 1792, height: 1040)], screen: main), "Chrome terpecah")
        assert(!FullScreenMonitorService.covers([CGRect(x: 1792, y: -200, width: 2560, height: 1440)], screen: main),
               "layar penuh di monitor lain tidak menyembunyikan notch di layar ini")
        assert(FullScreenMonitorService.covers([CGRect(x: 1792, y: -200, width: 2560, height: 1440)], screen: external))
        assert(!FullScreenMonitorService.covers([], screen: main))
        print("Penempatan layar dan deteksi layar penuh per monitor lulus")
    }
}
