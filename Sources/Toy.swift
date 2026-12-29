import AppKit
import Metal

enum Hat: Int, CaseIterable { case none, santa, beanie, gang }
enum Glasses: Int, CaseIterable { case auto, on, up, off }

// Matches Pose in Caret.metal. Angles are radians, distances are in toy space.
struct Pose {
    var rotation = SIMD4<Float>(0, 0, 0.07, 1)
    var gait = SIMD4<Float>.zero
    var face = SIMD4<Float>.zero
    var hat = SIMD4<Float>.zero

    var shades = SIMD4<Float>.zero  // lift, removal, gaze, blink

    var detail = SIMD4<Float>.zero // mouth opening, brow lift, embarrassed blush, recline

    init(_ move: Move, _ time: Double, _ facing: CGFloat, _ style: Hat, _ glasses: Glasses = .auto,
         target: CGPoint? = nil, yaw: CGFloat = 0) {
        let t = Float(time), side = Float(facing)
        func ease(_ a: Float, _ b: Float) -> Float {
            let x = min(1, max(0, (t-a)/(b-a)))
            return x*x*(3-2*x)
        }
        func pulse(_ at: Float, _ length: Float) -> Float {
            sin(.pi * min(1, max(0, (t-at)/length)))
        }
        let breathe = sin(t*3.9)
        let gang = style == .gang
        // Keep a sliver of cheek and the far foot visible in profile.
        let bearing = Float(yaw) - 0.435*sin(Float(yaw))
        var gaze = side * 0.028
        let blink = t.truncatingRemainder(dividingBy: 2.9)
        var lids = max(0, 1-abs(blink-2.76)*11)
        rotation.x = side*0.49
        rotation.w += 0.024*breathe
        hat.x = Float(style.rawValue)
        hat.y = 0.022*sin(t*4-0.7)
        var bounce: Float = 0
        switch move {
        case .idle:
            rotation.x = bearing
            rotation.y = 0.042*sin(t*2)
        case .walk, .run:
            let run = move == .run
            let phase = t * (run ? 24 : 15) * (gang ? 0.84 : 1)
            let step = sin(phase), hop = abs(cos(phase))
            let lift: Float = run ? 0.19 : 0.12
            gait = .init(step * (run ? 0.205 : 0.135), max(0,step)*lift, max(0,-step)*lift, -0.05*hop)
            rotation.y = step*0.112 - (run ? 0.21 : 0.07)*side
            rotation.x = bearing + step*0.085
            rotation.z += cos(Float(yaw))*(run ? 0.13 : 0.055)
            rotation.w += hop*0.12-0.08
            bounce = hop * (run ? 0.23 : 0.09)
            hat.y = 0.09*sin(phase-1)
            gaze = 0.044*side
            detail.x = 0.3*hop + (run ? 0.4 : 0)
            detail.y = 0.42*step
            if gang {
                rotation.z += 0.083*sin(2*phase-0.55)
                rotation.y += 0.045*sin(phase-0.55)
                bounce *= 0.74
                lids = max(lids,0.34*(1-hop))
                detail.x -= 0.44*(1-hop)
            }
            if run { face = .init(0,7,0.62,0) }
        case .tap:
            let hop = Hop(time)
            let air = Float(hop.height)
            let press = Float(hop.press)
            let outward = pulse(0.045,0.15)
            let returnArc = pulse(0.31,0.25)
            let focus = 1-ease(0.43,0.63)
            let aim = focus*(1-Float(hop.approach)*0.83)
            rotation = .init(side*0.32*aim, side*(0.10*returnArc-0.14*outward),
                             0.07+0.15*outward+0.10*press-0.12*returnArc,
                             1+air*0.18-Float(hop.squash))
            gait.w = -0.24*air - 0.085*press
            bounce = air
            hat.y = 0.12*sin(24*t-0.8)*pulse(0,0.64)
            hat.z = 0.073*pulse(0.10,0.17)+0.04*pulse(0.39,0.19)
            // Look ahead of the body, wince on contact and peek back on the way out.
            gaze = side*(0.046*aim + 0.031*returnArc)
            lids = 0.38*pulse(0,0.059) + ease(0.165,0.20)-ease(0.27,0.32)
            detail.x = outward + 0.52*returnArc - press
            detail.y = outward - press + 0.6*returnArc
            face = .init(gang ? 6 : 0,gang ? 8 : 7,(gang ? 0.34 : 0.62)+0.30*press,0)
            if style == .beanie && t > 0.46 { face.x = 9 }
            if style == .santa { face.z += 0.08 }
        case .wink:
            let tap = pulse(0,0.78)
            rotation.y = tap*0.23
            gait.y = tap*0.23
            face = .init(2,4,tap,0)
            hat.y = 0.115*sin(15*t)*tap
        case .jump, .wake:
            let up = pulse(0.12,0.5)
            bounce = up*0.58
            rotation.w += up*0.1-0.26*pulse(0,0.17)-0.21*pulse(0.6,0.17)
            gait.w = up*0.11
            rotation.y = sin(t*9)*up*0.23
            face = .init(gang ? 6 : 0,gang ? 8 : 7,0.45+0.4*up,0)
            lids = pulse(0,0.17)+pulse(0.6,0.17)
            detail.x = up-lids
            detail.y = up-lids
            hat.z = up*0.055
        case .drag:
            rotation.x = bearing
            rotation.y = -side*0.34+0.065*sin(28*t)
            rotation.w = 1.12
            face.y = 2
            gait = .init(0.21*sin(25*t),0.08,0.08,-0.16)
        case .roll:
            rotation.y = -2 * .pi * ease(0,0.65)
            rotation.w = 0.94
            gait.w = -0.18
            bounce = 0.24*pulse(0,0.65)
            face = .init(1,2,0.85,0)
        case .dizzy:
            rotation.x += 4 * .pi * ease(0,0.8)
            rotation.y = 0.48*sin(12*t)*(1-ease(1.3,2))
            rotation.w -= 0.22*pulse(0.68,1.3)
            face = .init(4,3,0.4,-0.018)
        case .love:
            let beat = abs(sin(t*7))
            rotation.y = 0.23*sin(7*t)
            bounce = beat*0.17
            face = .init(5,1,1,0)
            hat.y = 0.08*sin(t*14)
        case .sit:
            rotation.w = 1-0.2*ease(0,0.36)+breathe*0.026
            rotation.y = -0.065
            rotation.z = -0.08
            gait.w = -0.08
        case .sleep:
            let rest = ease(0,0.46)
            rotation = .init(0,0,-0.94*rest,0.95+0.022*breathe)
            gait.w = -0.08*rest
            bounce = -0.19*rest
            detail.w = rest
            face = .init(3,2,0.52,0)
        case .stretch:
            let reach = pulse(0,1.5)
            rotation.w += 0.24*reach
            rotation.z = -0.29*reach
            gait.w = -0.15*reach
            face = .init(3,2,0.3,0)
        case .fart:
            let turn = ease(0.02,0.34)-ease(1.03,1.50)
            let puff = pulse(0.42,0.38)
            let direction: Float = (target?.x ?? 1) < 0 ? -1 : 1
            let shy = ease(1.24,1.54)
            rotation.x = -direction*(turn*2.73 + 0.16*shy)
            rotation.z = 0.07-0.36*turn+0.18*shy
            rotation.y = 0.09*sin(31*t)*turn+0.065*sin(9*t)*shy
            rotation.w += -0.18*pulse(0.24,0.23)+puff*0.11-shy*0.08
            bounce = 0.22*puff
            face = .init(shy > 0 ? 8 : 3,shy > 0 ? 5 : 2,0.35+0.65*shy,0)
            detail.z = shy
            hat.z = 0.085*puff
        case .play:
            let chase = sin(t*6.28)
            rotation.y = -0.31*chase
            rotation.x = 0.72*chase
            rotation.z = -0.35*abs(chase)
            gait.y = max(0,-chase)*0.26
            gait.z = max(0,chase)*0.26
            face.y = 2
        }
        // The eyes and mouth move independently of the frames.
        shades.z = gaze
        shades.w = lids
        switch move {
        case .idle:
            shades.x = gang ? 0 : ease(1.1,1.4)
            shades.z += sin(t*3.1)*0.021
            switch style {
            case .none:
                shades.y = 1
                face = .init(0,5,0.75,0)
            case .santa:
                face = .init(t > 1.4 ? 1 : 0,t > 1.4 ? 1 : 0,0.65,0)
            case .beanie:
                shades.x = 1
                face = .init(9,t < 0.85 ? 1 : 5,0.65,0)
                rotation.y -= 0.12
            case .gang:
                shades.y = 1
                let nod = pulse(0.48,0.42) - 0.42*pulse(0.9,0.48)
                let glance = ease(0.2,0.4)-ease(1.48,1.78)
                shades.z -= 0.043*glance
                rotation.x -= 0.17*(ease(0.32,0.68)-ease(1.56,1.98))
                rotation.y += 0.065*glance
                rotation.z += 0.15*nod
                rotation.w -= 0.049*nod
                detail.x = -0.44*nod+0.21*glance
                detail.y = glance-1.24*nod
                shades.w = max(lids,0.41*nod)
                face = .init(6,6,0.46,0)
            }
        case .walk, .run:
            if move == .walk { shades.x = 1 }
            if gang {
                face = .init(6,6,0.42,0)
                shades.y = 1
            }
        case .tap, .jump:
            if gang || style == .none { shades.y = 1 }
            else { shades.x = 1 }
        case .wink, .roll, .wake:
            shades.x = 1
            if move == .wake && t < 0.24 { face = .init(7,2,0.5,0) }
            if move == .wink { face.y = 4 }
        case .drag, .dizzy, .love, .stretch, .sleep:
            shades.y = 1
            if move == .drag { face.x = 7 }
        case .sit:
            shades.x = 1
            shades.y = ease(0.55,0.84)
            switch style {
            case .gang: face = .init(6,6,0.45,0)
            case .none: face = .init(0,5,0.75,0)
            case .santa: face = .init(1,1,0.64,0)
            case .beanie: face = .init(9,5,0.5,0)
            }
            shades.z = 0.032*sin(t*2.5)
        case .play:
            shades.y = 1
            shades.z = 0.043*sin(t*6.28)
        case .fart:
            shades.y = 1
        }
        if glasses != .auto {
            shades.x = glasses == .up ? 1 : 0
            shades.y = glasses == .off ? 1 : 0
        }
        hat.w = (rotation.w-1)*0.78 + bounce + (style == .none && move != .sleep ? 0.12 : 0)
    }
}

final class ToyRenderer {
    private let pipeline: MTLComputePipelineState
    private let queue: MTLCommandQueue
    private var storage: MTLBuffer?

    enum Failure: Error { case unavailable, renderFailed }
    init(shader: URL) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw Failure.unavailable
        }
        self.queue = queue
        let library = try device.makeLibrary(source: String(contentsOf: shader, encoding: .utf8), options: nil)
        guard let function = library.makeFunction(name: "drawCaret") else { throw Failure.unavailable }
        pipeline = try device.makeComputePipelineState(function: function)
    }

    func image(_ pose: Pose, pixels: Int) throws -> CGImage {
        let count = pixels*pixels*4
        if storage == nil || storage!.length < count {
            storage = queue.device.makeBuffer(length: count, options: .storageModeShared)
        }
        guard let storage, let cmd = queue.makeCommandBuffer(),
              let encoder = cmd.makeComputeCommandEncoder() else { throw Failure.unavailable }
        var data = pose
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(storage, offset: 0, index: 0)
        encoder.setBytes(&data, length: MemoryLayout<Pose>.stride, index: 1)
        encoder.dispatchThreads(MTLSize(width: pixels, height: pixels, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
        encoder.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        if let error = cmd.error { throw error }
        guard let provider = CGDataProvider(data: Data(bytes: storage.contents(), count: count) as CFData),
              let image = CGImage(width: pixels, height: pixels, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: pixels*4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { throw Failure.renderFailed }
        return image
    }
}
