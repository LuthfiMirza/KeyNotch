import Cocoa
import SwiftUI

public final class NotchPanel: NSPanel {
    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.level = NSWindow.Level(Int(CGWindowLevelForKey(.statusWindow)) + 1)
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        self.isMovable = false
        self.isMovableByWindowBackground = false
        self.acceptsMouseMovedEvents = true
        self.hidesOnDeactivate = false
    }
    
    public override var canBecomeKey: Bool {
        // Allow becoming key so TextField (Notes tab or WhatsApp Quick Reply) can receive text input
        let isNotesActive = IslandState.shared.isExpanded && IslandState.shared.selectedTab == .notes
        let isWhatsAppReplyActive = IslandState.shared.activeHUD?.type == .whatsapp
        return isNotesActive || isWhatsAppReplyActive || IslandState.shared.acceptsTaskInput || IslandState.shared.acceptsClipboardSearch
    }
    
    public override var canBecomeMain: Bool {
        return false
    }
}
