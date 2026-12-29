import AppKit

/// A transparent stage used for both the floating companion and the large preview.
final class Stage: NSView {
    private let renderer: ToyRenderer
    private var previous: Pose?
    private var current: CGImage?
    private var action = Move.idle
    private var time = 0.0
    private var extent: CGFloat = 0

    init(_ renderer: ToyRenderer) {
        self.renderer = renderer
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ move: Move, time: Double, facing: CGFloat, hat: Hat, glasses: Glasses = .auto, size: CGFloat, dt: Double) throws {
        var pose = Pose(move, time, facing, hat, glasses)
        if let old = previous {
            let mix = Float(1-exp(-dt * 36))
            for axis in 0..<4 {
                var delta = pose.rotation[axis] - old.rotation[axis]
                if axis < 3 { delta = remainderf(delta,2 * .pi) }
                pose.rotation[axis] = old.rotation[axis] + mix * delta
            }
            let swing = Float(1-exp(-dt*16))
            pose.shades.x = old.shades.x + (pose.shades.x-old.shades.x)*swing
            pose.shades.y = old.shades.y + (pose.shades.y-old.shades.y)*swing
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
        ctx.scaleBy(x: 1, y: 0.18)
        let shadow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [NSColor.black.withAlphaComponent(0.21).cgColor, NSColor.clear.cgColor] as CFArray,
            locations: [0,1])!
        ctx.drawRadialGradient(shadow, startCenter: .zero, startRadius: 0,
                               endCenter: .zero, endRadius: 56, options: [])
        ctx.restoreGState()
        ctx.interpolationQuality = .high
        ctx.draw(current, in: CGRect(x: -90, y: -81, width: 180, height: 180))
        effects(ctx)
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
            for i in 0..<3 {
                let f = (t-0.84-Double(i)*0.13)/0.97
                guard f > 0, f < 1 else { continue }
                c.saveGState()
                c.setAlpha(min(1,(1-f)*2.4))
                c.beginTransparencyLayer(auxiliaryInfo: nil)
                let x = 6+78*sqrt(f), y = -14+f*48+sin(9*f+Double(i))*6
                let r = (8+sin(f*3)*12)*(1-Double(i)*0.21)
                let mint = NSColor(srgbRed: 0.69, green: 0.90, blue: 0.53, alpha: 1)
                for (dx,dy) in [(-0.55,0.0),(0.12,0.46),(0.55,-0.12),(0,-0.37)] {
                    disc(x+r*dx,y+r*dy,0.66*r,mint)
                }
                disc(x,y+r*0.73,0.14*r,.white)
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
        case .tap, .jump, .wake:
            let rise = min(1,t*2.2)
            for x in [-1.0,1.0] where rise < 1 {
                symbol("sparkle",x*(38+rise*18),rise*37,21*sin(.pi*rise),.systemYellow)
            }
        default: break
        }
    }
}
