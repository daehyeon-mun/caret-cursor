import AppKit

@main
struct RenderTests {
    static func main() throws {
        let renderer = try ToyRenderer(shader: URL(fileURLWithPath: "Resources/Caret.metal"))
        var samples = 0
        for hat in Hat.allCases {
            for move in Move.allCases {
                for i in 0..<21 {
                    let time = Double(i)*0.105
                    let pose = Pose(move,time,sin(time*7),hat)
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
        print("Passed \(samples) Metal render checks")
    }
}
