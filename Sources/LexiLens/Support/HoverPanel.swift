import AppKit
import SwiftUI

enum HoverPanelPositioner {
    static func calculateFrame(mouseLocation: NSPoint, panelSize: NSSize, visibleFrame: NSRect) -> NSRect {
        let x = mouseLocation.x - panelSize.width / 2
        
        // Check if there is enough space below the cursor
        let spaceBelow = mouseLocation.y - visibleFrame.minY
        let showAbove = spaceBelow < (panelSize.height + 30)
        
        let y = showAbove 
            ? mouseLocation.y + 12 
            : mouseLocation.y - panelSize.height - 12
            
        var rect = NSRect(origin: NSPoint(x: x, y: y), size: panelSize)
        
        // Clamp horizontal
        if rect.minX < visibleFrame.minX {
            rect.origin.x = visibleFrame.minX
        } else if rect.maxX > visibleFrame.maxX {
            rect.origin.x = visibleFrame.maxX - panelSize.width
        }
        
        // Clamp vertical
        if rect.minY < visibleFrame.minY {
            rect.origin.y = visibleFrame.minY
        } else if rect.maxY > visibleFrame.maxY {
            rect.origin.y = visibleFrame.maxY - panelSize.height
        }
        
        return rect
    }
}

final class HoverPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.level = .statusBar
        self.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        self.hidesOnDeactivate = false
    }
}

@MainActor
final class HoverPanelController: NSObject {
    static let shared = HoverPanelController()
    
    private var panel: HoverPanel?
    private var globalClickMonitor: Any?
    private var localEventMonitor: Any?
    private var store: LexiLensStore?
    
    func show(word: String, at mouseLocation: NSPoint, store: LexiLensStore) {
        self.store = store
        
        // Close existing panel first
        close()
        
        // Run database lookup
        store.menuBarMessage = nil
        store.menuBarQuery = word
        store.performLookup(word)
        
        let panelSize = NSSize(width: 340, height: 210)
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let frame = HoverPanelPositioner.calculateFrame(
            mouseLocation: mouseLocation,
            panelSize: panelSize,
            visibleFrame: screen.visibleFrame
        )
        
        let contentView = HoverLookupView(store: store, query: word, onClose: { [weak self] in
            self?.close()
        })
        
        let hostingView = NSHostingView(rootView: contentView)
        hostingView.frame = NSRect(origin: .zero, size: panelSize)
        
        let panel = HoverPanel(contentRect: frame)
        panel.contentView = hostingView
        
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        
        // Monitor clicks outside window to dismiss
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.close()
        }
        
        // Monitor Esc key inside panel view
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 { // Esc key code
                self?.close()
                return nil
            }
            return event
        }
    }
    
    func close() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
        panel?.orderOut(nil)
        panel = nil
    }
}
