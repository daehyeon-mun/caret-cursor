import Foundation

@main
struct MotionTests {
    static let display = CGRect(origin: CGPoint(x: -1200, y: -100), size: CGSize(width: 1200, height: 800))
    static let home = CGPoint(x: -600, y: 300)
    static let height: CGFloat = 48
    static let right = display.origin.x + display.size.width
    static let top = display.origin.y + display.size.height

    static func tick(_ m: Motion, _ dt: Double = 1.0 / 60, _ p: CGPoint = home,
                     buttons: Int = 0, clicks: Int = 0, scroll: CGFloat = 0) {
        m.step(dt: dt, pointer: p, screen: display, size: height,
               buttons: buttons, clicks: clicks, scroll: scroll)
        precondition((display.origin.x + height / 2 ... right - height / 2).contains(m.center.x))
        precondition((display.origin.y + height / 2 ... top - height / 2).contains(m.center.y))
        precondition((-1...1).contains(m.facing))
    }

    static func durations() {
        let durations: [Move: Double] = [.fart: 2.5, .dizzy: 2, .love: 1.8, .jump: 0.8,
                                        .tap: 0.64, .wink: 0.8, .roll: 0.65, .wake: 0.8,
                                        .stretch: 1.5, .play: 3]
        for (action, duration) in durations {
            for hz in [20, 60, 120] {
                let m = Motion()
                tick(m)
                m.trigger(action)
                for frame in 1..<Int((duration * Double(hz)).rounded(.up)) {
                    let p = CGPoint(x: home.x + (frame % 2 == 0 ? 60 : -60), y: home.y)
                    tick(m, 1 / Double(hz), p)
                    precondition(m.move == action && abs(m.elapsed - Double(frame) / Double(hz)) < 1e-8)
                }
                tick(m, 1 / Double(hz))
                precondition(m.move != action, action.rawValue)
            }
        }
    }

    static func buttons() {
        let m = Motion()
        for (mask, action) in [(1, Move.tap), (2, .fart), (4, .jump)] {
            m.trigger(.play)
            tick(m, clicks: mask)
            precondition(m.move == action && m.elapsed == 0)
        }
        tick(m, buttons: 1, clicks: 1)
        tick(m, 0.05, CGPoint(x: -598, y: 300), buttons: 1)
        precondition(m.move == .tap)
        tick(m, 0.05, CGPoint(x: -595, y: 300), buttons: 1)
        precondition(m.move == .drag)
        tick(m, buttons: 1)
        precondition(m.move == .drag)
        tick(m)
        precondition(m.move != .drag)
        tick(m, scroll: -1)
        tick(m, scroll: 1)
        precondition(m.move == .roll && m.elapsed > 0)
        tick(m, 0.65)
        precondition(m.move != .roll)
    }

    static func gestures() {
        for (amplitude, interval, reaction) in [(60.0, 0.06, Move.dizzy), (20, 0.17, .love)] {
            let m = Motion()
            tick(m)
            for sign in [1.0, -1, 1, -1] {
                tick(m, interval, CGPoint(x: home.x + sign * amplitude, y: home.y))
            }
            precondition(m.move == reaction)
        }
        let m = Motion()
        tick(m)
        for frame in 1...20 {
            tick(m, 1.0 / 60, CGPoint(x: home.x + CGFloat(frame), y: home.y))
        }
        precondition(m.move == .walk && m.facing > 0.5)
        for frame in 1...20 {
            let old = m.facing
            tick(m, 1.0 / 60, CGPoint(x: home.x + 20 - CGFloat(frame * 14), y: home.y))
            precondition(abs(old - m.facing) < 0.35)
        }
        precondition(m.move == .run && m.facing < -0.9)
        let last = CGPoint(x: -860, y: 300)
        tick(m, 1, last)
        precondition(m.move == .idle && abs(m.facing) < 0.01)
        let settled = m.center
        var seen = Set<Move>()
        for _ in 0..<3 {
            for _ in 0..<340 {
                tick(m, 0.1, last)
                seen.insert(m.move)
                precondition(m.center.x == settled.x && m.center.y == settled.y)
            }
            precondition(m.move == .sleep)
            tick(m, 0.1, home)
            precondition(m.move == .wake)
            tick(m, 1, last)
        }
        precondition(seen.isSuperset(of: [.sit, .stretch, .play, .fart, .sleep]))
    }

    static func edges() {
        for y in [display.origin.y, home.y, top] {
            let m = Motion()
            for x in stride(from: display.origin.x, through: right, by: 2) {
                let old = m.center
                let p = CGPoint(x: x, y: y)
                tick(m, 1.0 / 60, p)
                if x > display.origin.x {
                    precondition(hypot(old.x - m.center.x, old.y - m.center.y) < 18)
                }
                precondition(hypot(m.center.x - x, m.center.y - y) > height / 2)
            }
            precondition(m.center.x < right - height / 2)
            for x in stride(from: right, through: display.origin.x, by: -16) {
                tick(m, 1.0 / 60, CGPoint(x: x, y: y))
                precondition(hypot(m.center.x - x, m.center.y - y) > height / 2)
            }
        }
        let m = Motion()
        tick(m)
        let fixed = m.center
        tick(m, 1.0 / 60, CGPoint(x: home.x + 0.1, y: home.y))
        precondition(m.center.x == fixed.x)
        let edge = CGPoint(x: right - 28, y: home.y)
        tick(m, 1.0 / 60, edge)
        precondition(hypot(m.center.x - edge.x, m.center.y - edge.y) > height / 2)
    }

    static func clickTargets() {
        for hz in [30,60,120] {
            for p in [home,CGPoint(x: right-40, y: 200)] {
                let m = Motion()
                tick(m,0.1,p)
                for mask in [1,2] {
                    tick(m,0.01,p,clicks:mask)
                    precondition(m.move == (mask == 1 ? .tap : .fart))
                    let initial = m.target!
                    if mask == 1 {
                        precondition(abs(m.center.x+initial.x*height/100-p.x) < 0.01)
                        precondition((p == home) == (m.facing < 0))
                    } else { precondition((p == home) == (initial.x < 0)) }
                    let contact = mask == 1 ? 0.27 : 0.90
                    for _ in 0..<Int(Double(hz)*contact) {
                        tick(m,1/Double(hz),CGPoint(x:p.x-18,y:p.y+12))
                        if mask == 1 {
                            let mark = m.target!
                            precondition(abs(m.center.x+mark.x*height/100-p.x) < 0.01)
                            precondition(abs(m.center.y+mark.y*height/100-p.y) < 0.01)
                        }
                    }
                    let target = m.target!
                    if mask == 1 { precondition(abs(target.x) < 0.001) }
                    precondition(abs(m.center.x+target.x*height/100-p.x) < 0.01)
                    precondition(abs(m.center.y+target.y*height/100-p.y) < 0.01)
                    tick(m,3,p)
                    precondition(m.target == nil)
                }
            }
        }
    }

    static func repeatClick() {
        let m = Motion()
        tick(m)
        let moving = CGPoint(x: home.x+24, y: home.y+15)
        tick(m,1/60,moving)
        let relative = m.target!
        precondition(hypot(m.center.x+relative.x*height/100-moving.x,
                           m.center.y+relative.y*height/100-moving.y) < 0.001)
        tick(m,clicks:1)
        tick(m,0.15)
        let first = m.center
        tick(m,clicks:1)
        precondition(m.center == first && m.elapsed == 0)
        tick(m,0.23,moving)
        precondition(abs(m.center.x-home.x) < 0.01)
        tick(m,0.45,moving)
        precondition(m.move == .idle && m.target == nil)
    }

    static func directions() {
        for hz in [30,60,120] {
            let dt = 1/Double(hz)
            for i in 0..<8 {
                let angle = Double(i) * .pi / 4
                let m = Motion()
                tick(m)
                var p = home
                for _ in 0..<(hz/2) {
                    p.x += 240*dt*sin(angle)
                    p.y -= 240*dt*cos(angle)
                    let old = m.yaw
                    tick(m,dt,p)
                    precondition(abs((m.yaw-old).remainder(dividingBy: 2 * .pi)) <= 18*dt+1e-6)
                }
                precondition(m.move == .walk && cos(m.yaw-angle) > 0.999)
                let bearing = m.yaw
                tick(m,0.21,p)
                precondition(m.yaw == bearing)
                tick(m,0.5,p)
                precondition(m.yaw == 0)
            }
        }
        let m = Motion()
        tick(m)
        for i in 1...45 {
            let p = CGPoint(x: home.x + Double(min(i,45-i)),y: home.y+Double(i)*7)
            tick(m,1/60,p)
            if i >= 20 { precondition(cos(m.yaw) < -0.95) }
        }
    }

    static func main() {
        durations()
        buttons()
        gestures()
        edges()
        clickTargets()
        repeatClick()
        directions()
        print("7 motion test groups passed")
    }
}
