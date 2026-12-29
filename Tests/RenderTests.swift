import AppKit

@main
struct RenderTests {
    static func verifyFade(_ renderer: ToyRenderer) throws {
        for (yaw, lift): (Float, Float) in [(0, 0), (1.2, 0), (-0.9, 1)] {
            var pose = Pose(.idle, 0, 0, .none, .on)
            pose.rotation.x = yaw
            pose.shades.x = lift
            func render(_ removal: Float) throws -> [UInt8] {
                pose.shades.y = removal
                let image = try renderer.image(pose, pixels: 256)
                let data = image.dataProvider!.data!
                return Array(UnsafeBufferPointer(start: CFDataGetBytePtr(data), count: CFDataGetLength(data)))
            }
            let on = try render(0), off = try render(1)
            let changed = on.indices.filter { on[$0] != off[$0] }.count
            precondition(changed > 100)
            for removal: Float in [0.125, 0.5, 0.875] {
                let fade = try render(removal)
                var maxError: Float = 0
                var translucent = 0
                for i in fade.indices {
                    let expected = Float(on[i]) * (1 - removal) + Float(off[i]) * removal
                    maxError = max(maxError, abs(Float(fade[i]) - expected))
                    precondition(fade[i] <= fade[i | 3], "Non-premultiplied channel at \(i)")
                    if i % 4 == 3 && fade[i] > 0 && fade[i] < 255 { translucent += 1 }
                }
                precondition(maxError <= 1 && (yaw != 1.2 || translucent > 0))
            }
        }
    }

    static func main() throws {
        let renderer = try ToyRenderer(shader: URL(fileURLWithPath: "Resources/Caret.metal"))
        try verifyFade(renderer)
        for style in Hat.allCases {
            let nap = Pose(.sleep,1.2,0,style)
            precondition(nap.rotation.y == 0 && nap.rotation.z < -0.9 && nap.rotation.w > 0.9)
            let shy = Pose(.fart,1.92,0,style)
            precondition(shy.detail.z > 0.95 && shy.face.x != 2)
            let hop = Pose(.tap,0.14,0,style)
            precondition(hop.hat.w > 0.5 && hop.gait.y == hop.gait.z)
        }
        var samples = 0
        for hat in Hat.allCases {
            for move in Move.allCases {
                for i in 0..<(21 * Glasses.allCases.count) {
                    let time = Double(i % 21)*0.105
                    let mode = Glasses.allCases[i / 21]
                    let pose = Pose(move,time,sin(time*7),hat,mode)
                    switch mode {
                    case .auto: break
                    case .on: precondition(pose.shades.x == 0 && pose.shades.y == 0)
                    case .up: precondition(pose.shades.x == 1 && pose.shades.y == 0)
                    case .off: precondition(pose.shades.y == 1)
                    }
                    let image = try renderer.image(pose, pixels: 128)
                    let data = image.dataProvider!.data!
                    let bytes = CFDataGetBytePtr(data)!
                    var pixels = 0
                    for y in 0..<128 {
                        for x in 0..<128 where bytes[4*(128*y+x)+3] != 0 {
                            precondition((1..<127).contains(x) && (1..<127).contains(y),
                                "Clipped \(move) \(hat) \(time)")
                            pixels += 1
                        }
                    }
                    precondition(pixels > 800, "Missing body for \(move) \(hat) \(time)")
                    samples += 1
                }
            }
        }
        precondition(Pose(.idle, 0, 0, .santa).shades.x == 0)
        precondition(Pose(.idle, 1.5, 0, .santa).shades.x == 1)
        precondition(Pose(.idle, 0, 0, .gang).shades.y == 1)
        precondition(Pose(.sleep, 0, 0, .beanie).shades.y == 1)
        print("Passed \(samples) Metal render checks")
    }
}
