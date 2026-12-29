import AppKit

/// A transparent stage used for both the floating companion and the large preview.
final class Stage: NSView {
    private let renderer: ToyRenderer
    private var previous: Pose?
    private var current: CGImage?
    private var action = Move.idle
    private var time = 0.0
    private var extent: CGFloat = 0
    private var target: CGPoint?

    init(_ renderer: ToyRenderer) {
        self.renderer = renderer
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ move: Move, time: Double, facing: CGFloat, hat: Hat, glasses: Glasses = .auto, size: CGFloat, dt: Double,
              target: CGPoint? = nil, yaw: CGFloat = 0) throws {
        self.target = target
        var pose = Pose(move, time, facing, hat, glasses, target: target, yaw: yaw)
        if let old = previous {
            // The short compression at impact must coincide with the click mark.
            let mix = Float(1-exp(-dt * (move == .tap ? 88 : 36)))
            for axis in 0..<4 {
                var delta = pose.rotation[axis] - old.rotation[axis]
                if axis < 3 { delta = remainderf(delta,2 * .pi) }
                var advance = mix * delta
                if axis == 0 && move != .dizzy {
                    let limit = Float(dt)*24
                    advance = min(limit,max(-limit,advance))
                }
                pose.rotation[axis] = old.rotation[axis] + advance
            }
            let swing = Float(1-exp(-dt*16))
            // Keep the last hinge angle while fading out. An invisible
            // pair can move directly to its new hinge angle before fading in.
            if pose.shades.y == 1 {
                pose.shades.x = old.shades.x
            } else if old.shades.y < 1 {
                pose.shades.x = old.shades.x + (pose.shades.x-old.shades.x)*swing
            }
            let fade = Float(min(1,dt/0.20))
            pose.shades.y = old.shades.y + min(fade,max(-fade,pose.shades.y-old.shades.y))
            pose.detail = old.detail + (pose.detail-old.detail)*mix
            pose.shades.z = old.shades.z + (pose.shades.z-old.shades.z)*mix
            pose.gait = old.gait + (pose.gait-old.gait)*mix
            pose.hat.w = old.hat.w + (pose.hat.w-old.hat.w)*mix
        }
        previous = pose
        extent = size
        action = move
        self.time = time
        current = try renderer.image(pose, pixels: Int(ceil(size * (size > 105 ? 5 : 6))))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext, let current else { return }
        ctx.translateBy(x: bounds.midX, y: bounds.midY)
        ctx.scaleBy(x: extent/100, y: extent/100)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -45)
        let air = action == .tap ? Hop(time).height : 0
        ctx.setAlpha(1-air)
        ctx.scaleBy(x: 1-air*0.65, y: 0.18)
        let shadow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [NSColor.black.withAlphaComponent(0.21).cgColor, NSColor.clear.cgColor] as CFArray,
            locations: [0,1])!
        ctx.drawRadialGradient(shadow, startCenter: .zero, startRadius: 0,
                               endCenter: .zero, endRadius: 56, options: [])
        ctx.restoreGState()
        if let target, action == .tap || action == .walk || action == .run {
            drawPointer(ctx, at: target)
        }
        ctx.interpolationQuality = .high
        ctx.draw(current, in: CGRect(x: -90, y: -81, width: 180, height: 180))
        effects(ctx)
    }

    private func drawPointer(_ c: CGContext, at point: CGPoint) {
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x: point.x, y: point.y)
        let blue = NSColor(srgbRed: 0.02, green: 0.38, blue: 0.94, alpha: 1)
        let tapping = action == .tap
        let age = time - Hop.contact
        let fade = tapping ? min(1,max(0,1-age/0.25)) : 1
        guard fade > 0 else { return }
        c.setAlpha(fade)
        let radius = max(4,min(7,340/extent))
        let dot = CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius)
        c.setFillColor(NSColor.white.cgColor)
        c.fillEllipse(in: dot.insetBy(dx:-2,dy:-2))
        c.setFillColor(blue.cgColor)
        c.fillEllipse(in: dot)
        guard tapping else { return }
        if age < 0 {
            let progress = time/Hop.contact
            let r = radius+5+13*sin(.pi*progress)
            c.setLineWidth(5)
            c.setStrokeColor(NSColor.white.cgColor)
            c.strokeEllipse(in:CGRect(x:-r,y:-r,width:2*r,height:2*r))
            c.setLineWidth(3)
            c.setStrokeColor(blue.cgColor)
            c.strokeEllipse(in:CGRect(x:-r,y:-r,width:2*r,height:2*r))
        } else {
            // Fan out below the feet, leaving the eyes and pointer unobscured.
            let travel = 1-fade*fade*fade
            c.setLineCap(.round)
            for sign in [-1.0,1.0] {
                for angle in [-0.76,-0.24,0.27] {
                    let r = 29 + 29*travel
                    let start = CGPoint(x:sign*r*cos(angle),y:r*sin(angle))
                    let end = CGPoint(x:sign*(r+15*fade)*cos(angle),y:(r+15*fade)*sin(angle))
                    for (width,color) in [(8.0,NSColor.white),(4.5,blue)] {
                        c.setLineWidth(width)
                        c.setStrokeColor(color.cgColor)
                        c.strokeLineSegments(between:[start,end])
                    }
                }
            }
        }
    }

    private func effects(_ c: CGContext) {
        let t = time
        func disc(_ x: Double, _ y: Double, _ r: Double, _ color: NSColor) {
            c.setFillColor(color.cgColor)
            c.fillEllipse(in: CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
        }
        func symbol(_ name: String, _ x: Double, _ y: Double, _ size: Double, _ color: NSColor) {
            guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [color])) else { return }
            icon.draw(in: CGRect(x:x-size/2,y:y-size/2,width:size,height:size))
        }
        switch action {
        case .fart:
            let aim = target ?? CGPoint(x: 65,y: 0)
            let side: Double = aim.x < 0 ? -1 : 1
            let mint = NSColor(srgbRed: 0.68,green: 0.89,blue: 0.48,alpha: 1)
            let lime = NSColor(srgbRed: 0.84,green: 0.95,blue: 0.58,alpha: 1)
            // A narrow burst travels from the rump to the click. The front
            // opens out into a ring, with smaller flecks trailing behind.
            for i in 0..<14 {
                let index = Double(i)
                let age = t-0.45-index*0.021
                guard age > 0 && age < 0.94 else { continue }
                let travel = min(1,age/0.32)
                let spread = max(0,(age-0.24)/0.70)
                let radius = (1-pow(1-spread,2))*(i < 8 ? 46.0 : 29.0)
                let angle = index*2.4
                let x = aim.x+(10*side-aim.x)*pow(1-travel,2)+cos(angle)*radius
                let y = aim.y+(-10-aim.y)*pow(1-travel,2)+sin(angle)*radius+17*spread
                let r = min(1,age*9)*(1-spread*0.65)*(i < 8 ? 12+3*sin(angle) : 6)
                c.saveGState()
                c.setAlpha((1-spread*spread)*0.84)
                c.beginTransparencyLayer(auxiliaryInfo: nil)
                let color = i.isMultiple(of: 3) ? lime : mint
                disc(x,y,r,color)
                disc(x+r*0.65,y-r*0.18,r*0.65,color)
                disc(x-r*0.46,y+r*0.64,r*0.54,color)
                if i.isMultiple(of: 2) { disc(x-r*0.29,y+r*0.54,r*0.17,.white) }
                c.endTransparencyLayer()
                c.restoreGState()
            }
        case .love, .wink:
            for i in 0..<(action == .wink ? 1 : 4) {
                let f = (t-Double(i)*0.29)/0.82
                if f>0 && f<1 {
                    let side: Double = i%2 == 0 ? 1 : -1
                    symbol("heart.fill",side*(45+12*sin(4*f)),11+63*f,23*sin(f * .pi),.systemPink)
                }
            }
        case .dizzy:
            for i in 0..<3 {
                let phase = t*7+Double(i)*2.094
                symbol("star.fill",53*cos(phase),51+11*sin(phase),16+5*sin(phase),.systemYellow)
            }
        case .sleep:
            for i in 0...2 {
                let f = (t*0.48+Double(i)/3).truncatingRemainder(dividingBy:1)
                let size = 12+f*13
                ("z" as NSString).draw(at:CGPoint(x:29+f*24,y:9+f*42),
                    withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:.heavy),
                                    .foregroundColor:NSColor.systemBlue.withAlphaComponent(sin(f * .pi))])
            }
        case .play:
            let phase = 6.28*t
            let x = 56*sin(phase), y = -36+abs(cos(phase))*75
            disc(x,y,10,.systemOrange)
            disc(x-3,y+4,2.6,.white)
        case .jump, .wake:
            let rise = min(1,t*2.2)
            for x in [-1.0,1.0] where rise < 1 {
                symbol("sparkle",x*(38+rise*18),rise*37,21*sin(.pi*rise),.systemYellow)
            }
        default: break
        }
    }
}
