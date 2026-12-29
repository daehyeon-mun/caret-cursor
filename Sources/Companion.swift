import AppKit
import SwiftUI

final class Companion {
    let preferences: Preferences
    let motion = Motion()
    let overlay: NSPanel
    let desktop: Stage
    let preview: Stage
    let controls: NSHostingController<Controls>
    private let rehearsal = Motion()
    var previewMove: Move { rehearsal.move }

    init(renderer: ToyRenderer, preferences: Preferences) throws {
        self.preferences = preferences
        desktop = Stage(renderer)
        preview = Stage(renderer)
        overlay = NSPanel(contentRect: .zero, styleMask: [.borderless,.nonactivatingPanel],
                          backing: .buffered, defer: false)
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.ignoresMouseEvents = true
        overlay.hidesOnDeactivate = false
        overlay.level = .statusBar
        overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        overlay.contentView = desktop
        let icons = try Hat.allCases.map { hat in
            let image = try renderer.image(Pose(.idle, 0, 0, hat), pixels: 180)
            return NSImage(cgImage: image, size: NSSize(width: 90, height: 90))
        }
        controls = NSHostingController(rootView: Controls(preferences: preferences, stage: preview,
            icons: icons, perform: { [rehearsal,motion] move in
                rehearsal.trigger(move)
                motion.trigger(move)
            }))
        controls.safeAreaRegions = []
    }

    func update(dt: Double, pointer: CGPoint, screen: CGRect, buttons: Int, clicks: Int,
                scroll: CGFloat, panelOpen: Bool) throws {
        let size = preferences.size
        motion.step(dt: dt, pointer: pointer, screen: screen, size: size,
                    buttons: buttons, clicks: clicks, scroll: scroll)
        if panelOpen {
            rehearsal.step(dt: dt, pointer: .zero, screen: screen, size: 100,
                           buttons: 0, clicks: 0, scroll: 0)
            try preview.show(rehearsal.move, time: rehearsal.elapsed, facing: 0,
                             hat: preferences.hat, glasses: preferences.glasses, size: 114, dt: dt)
        }
        guard preferences.enabled && !panelOpen else {
            if overlay.isVisible { overlay.orderOut(nil) }
            return
        }
        // Context menus sit above normal windows. Keep the click-through
        // puff visible over the menu during the right-click reaction.
        let level: NSWindow.Level = motion.move == .fart ? .init(rawValue: NSWindow.Level.popUpMenu.rawValue+1) : .statusBar
        if overlay.level != level { overlay.level = level }
        let p = motion.center
        // A side change can put the pointer more than one body height above the toy.
        let extent = ceil(size*3)
        let frame = NSRect(x: (p.x-extent/2).rounded(), y: (p.y-extent/2).rounded(),
                           width: extent, height: extent)
        if overlay.frame != frame { overlay.setFrame(frame, display: false) }
        try desktop.show(motion.move, time: motion.elapsed, facing: motion.facing,
                         hat: preferences.hat, glasses: preferences.glasses, size: size, dt: dt,
                         target: motion.target, yaw: motion.yaw)
        if !overlay.isVisible { overlay.orderFrontRegardless() }
    }
}
