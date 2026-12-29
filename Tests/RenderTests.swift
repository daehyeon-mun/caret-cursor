import AppKit

@main
struct RenderTests {
    static func main() throws {
        let renderer = try ToyRenderer(shader: URL(fileURLWithPath: "Resources/Caret.metal"))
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
