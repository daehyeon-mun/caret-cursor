import Foundation
import CoreGraphics

enum Move: String, CaseIterable {
    case idle, walk, run, tap, wink, jump, drag, roll, dizzy, love, sit, stretch, sleep, wake, fart, play

    fileprivate var duration: Double? {
        switch self {
        case .tap: return 0.64
        case .roll: return 0.65
        case .wink, .jump, .wake: return 0.8
        case .stretch: return 1.5
        case .love: return 1.8
        case .dizzy: return 2
        case .fart: return 2.5
        case .play: return 3
        default: return nil
        }
    }
}

// One clock drives lateral travel, airtime and compression in the rig.
struct Hop {
    static let contact = 0.19
    let approach: Double
    let retreat: Double
    let height: Double
    let squash: Double
    let press: Double

    init(_ time: Double) {
        func phase(_ a: Double, _ b: Double) -> Double {
            min(1, max(0, (time-a)/(b-a)))
        }
        func arc(_ p: Double) -> Double { 4*p*(1-p) }
        func smooth(_ x: Double) -> Double { x*x*(3-2*x) }
        let forward = phase(0.05,Self.contact)
        let back = phase(0.31,0.56)
        approach = smooth(forward)
        retreat = smooth(back)
        height = 0.56*arc(forward) + 0.35*arc(back)
        press = arc(phase(Self.contact,0.31))
        squash = 0.14*arc(phase(0,0.05)) + 0.21*press + 0.10*arc(phase(0.56,0.64))
    }
}

final class Motion {
    private var restingCenter = CGPoint.zero
    private var click: (point: CGPoint, placement: CGPoint, size: CGFloat, start: CGPoint)?

    // The resting follower keeps tracking during a gesture. Only the displayed
    // position commits to the sampled click, then rejoins the moving pointer.
    var center: CGPoint {
        guard let click else { return restingCenter }
        func smooth(_ t: Double) -> Double {
            let u = min(1,max(0,t))
            return u*u*(3-2*u)
        }
        if move == .tap {
            let hop = Hop(elapsed)
            func axis(_ start: CGFloat, _ landing: CGFloat, _ end: CGFloat) -> CGFloat {
                start + (landing-start)*hop.approach + (end-landing)*hop.retreat
            }
            return CGPoint(x: axis(click.start.x,click.placement.x,restingCenter.x),
                           y: axis(click.start.y,click.placement.y,restingCenter.y))
        }
        let amount = smooth(elapsed/0.28) - smooth((elapsed-1.54)/0.96)
        return CGPoint(x: restingCenter.x+(click.placement.x-restingCenter.x)*amount,
                       y: restingCenter.y+(click.placement.y-restingCenter.y)*amount)
    }

    // Keep the mark under the live pointer, then pin it to the press throughout the hop.
    // The puff uses its final placement as its aiming reference during the turn.
    var target: CGPoint? {
        guard let point = click?.point ?? (move == .walk || move == .run ? previous : nil) else { return nil }
        let origin = move == .fart ? (click?.placement ?? center) : center
        let unit = 100/(click?.size ?? displaySize)
        return CGPoint(x: (point.x-origin.x)*unit, y: (point.y-origin.y)*unit)
    }
    private(set) var move = Move.idle
    private(set) var elapsed = 0.0
    private(set) var yaw: CGFloat = 0
    private var lastBearing: CGFloat = 0
    private var course = CGPoint.zero
    private var stopped = 0.0
    private var displaySize: CGFloat = 1
    var facing: CGFloat {
        guard move == .tap, let click else { return sin(yaw) }
        return min(1,max(-1,(click.point.x-click.start.x)/(click.size*0.4)))
    }

    // AppKit's positive Y points away from the viewer. Turn along the shorter
    // arc even when the pointer crosses the seam between +π and -π.
    private func steer(dx: CGFloat, dy: CGFloat, dt: Double) {
        let distance = hypot(dx,dy)
        let turn: CGFloat
        if distance > 0 {
            stopped = 0
            // Average nearby directions so single-pixel stair steps read as a diagonal.
            let blend = 1-exp(-min(distance/2,dt*40))
            course.x += (dx/distance-course.x)*blend
            course.y += (dy/distance-course.y)*blend
            guard hypot(course.x,course.y) > 0.08 else { return }
            turn = atan2(course.x,-course.y)
        } else {
            stopped += dt
            guard stopped > 0.28 else { return }
            course = .zero
            let t = min(1,(stopped-0.28)/0.36)
            yaw = lastBearing*(1-t*t*(3-2*t))
            return
        }
        let delta = (turn-yaw).remainder(dividingBy: 2 * .pi)
        let limit = dt*18
        yaw += max(-limit,min(limit,delta*(1-exp(-dt*21))))
        yaw = yaw.remainder(dividingBy: 2 * .pi)
        lastBearing = yaw
    }

    private var previous: CGPoint?
    private var press: CGPoint?
    private var dragging = false
    private var speed: CGFloat = 0
    private var quiet = 0.0
    private var preview = false
    private var wiggle = Wiggle()
    private var naps = 0

    func trigger(_ move: Move) {
        start(move)
        preview = true
        quiet = 0
        wiggle = Wiggle()
    }

    private func start(_ next: Move) {
        click = nil
        move = next
        elapsed = 0
        preview = false
    }

    func step(dt: Double, pointer: CGPoint, screen: CGRect, size: CGFloat,
              buttons: Int, clicks: Int, scroll: CGFloat) {
        let dt = max(0, dt)
        let last = previous ?? pointer
        let pointer = hypot(pointer.x - last.x, pointer.y - last.y) > 0.25 ? pointer : last
        let dx = pointer.x - last.x
        let dy = pointer.y - last.y
        let distance = hypot(dx, dy)
        let moving = distance > 0
        let resting = quiet
        quiet = moving || buttons != 0 || clicks != 0 || scroll != 0 ? 0 : quiet + dt
        let repeatFrom = move == .tap && click != nil && clicks & 1 != 0 ? center : nil
        elapsed += dt
        let rate = max(dt, 0.001)
        speed += (min(3000, distance / rate) - speed) * (1 - exp(-rate * 14))
        steer(dx: dx, dy: dy, dt: dt)
        displaySize = max(1,size)
        follow(pointer, screen, max(1, size), dt)
        previous = pointer

        if buttons & 1 == 0 {
            press = nil
            dragging = false
        } else if press == nil || clicks & 1 != 0 {
            press = pointer
            dragging = false
        } else if let press, hypot(pointer.x - press.x, pointer.y - press.y) >= 4 {
            dragging = true
        }

        if clicks != 0 || buttons != 0 || scroll != 0 || quiet > 0.35 {
            wiggle = Wiggle()
        }
        if clicks & 7 != 0 {
            start(clicks & 1 != 0 ? .tap : clicks & 2 != 0 ? .fart : .jump)
            if move == .tap || move == .fart {
                let side: CGFloat = restingCenter.x < pointer.x ? -1 : 1
                let size = max(1,size)
                let x = pointer.x + (move == .tap ? 0 : side * size * 0.68)
                let y = pointer.y + size * (move == .tap ? 0.245 : 0.06)
                let margin = size*0.50
                let placement = CGPoint(x: min(screen.maxX-margin,max(screen.minX+margin,x)),
                                        y: min(screen.maxY-margin,max(screen.minY+margin,y)))
                var start = restingCenter
                if let from = repeatFrom, hypot(from.x-pointer.x,from.y-pointer.y) < size*1.2 {
                    start = from
                }
                click = (pointer, placement, size, start)
            }
            return
        }
        let performing = elapsed + 1e-9 < (move.duration ?? (preview ? 2 : 0))
        if preview && performing { return }
        preview = false
        if dragging {
            if move != .drag { start(.drag) }
            return
        }
        if scroll != 0 {
            if move != .roll || !performing { start(.roll) }
            return
        }
        if performing { return }
        if move == .sleep && moving {
            start(.wake)
            return
        }
        if buttons == 0, let reaction = wiggle.sample(pointer, dt) {
            start(reaction)
            return
        }

        let next: Move
        if quiet >= 32 {
            if move != .sleep { naps += 1 }
            next = .sleep
        } else if resting < 22 && quiet >= 22 && naps % 3 == 2 {
            next = .fart
        } else if resting < 14 && quiet >= 14 {
            next = .play
        } else if resting < 8 && quiet >= 8 {
            next = .stretch
        } else if quiet >= 4 {
            next = .sit
        } else if quiet < 0.14 && speed > (move == .run ? 310 : 450) {
            next = .run
        } else if quiet < 0.14 && speed > (move == .walk ? 6 : 14) {
            next = .walk
        } else {
            next = .idle
        }
        if next != move { start(next) }
    }

    // Sweep around the pointer on the way to the opposite side near a display edge.
    private var side: CGFloat = 1
    private var desiredSide: CGFloat = 1
    private var arc: CGFloat = -1

    private func follow(_ p: CGPoint, _ screen: CGRect, _ size: CGFloat, _ dt: Double) {
        let margin = size * 0.56
        let offset = size * 0.82 + 5
        let maxX = screen.origin.x + screen.size.width
        let maxY = screen.origin.y + screen.size.height
        let left = p.x - screen.origin.x
        let right = maxX - p.x
        if side == desiredSide {
            arc = p.y - screen.origin.y < offset + margin ? 1 : -1
        }
        if min(left, right) < offset + margin + size * 0.35 {
            desiredSide = left > right ? -1 : 1
        }
        let warp = previous.map { abs($0.x - p.x) > 3 * size } ?? true
        if warp { side = desiredSide }
        let turn = CGFloat(dt * 9)
        side += max(-turn, min(turn, desiredSide - side))
        let lift = 1 - side * side
        let target = CGPoint(x: p.x + side * offset,
                             y: p.y - size * 0.26 * (1 - lift) + arc * offset * lift)
        let blend = warp ? 1 : 1 - exp(-dt * 22)
        func axis(_ position: CGFloat, _ goal: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            if high - low <= 2 * margin { return (low + high) / 2 }
            let lag = min(size * 0.28, abs(position - goal) * (1 - blend))
            let value = lag < 0.01 ? goal : goal + (position < goal ? -lag : lag)
            return min(high - margin, max(low + margin, value))
        }
        restingCenter.x = axis(restingCenter.x, target.x, screen.origin.x, maxX)
        restingCenter.y = axis(restingCenter.y, target.y, screen.origin.y, maxY)
        // A fast approach can use up the horizontal clearance before the turn finishes.
        let dx = restingCenter.x - p.x
        if hypot(dx, restingCenter.y - p.y) < margin && screen.size.height >= 4 * margin {
            let lift = sqrt(margin * margin - dx * dx)
            let y = p.y + arc * lift
            restingCenter.y = y < screen.origin.y + margin || y > maxY - margin ? p.y - arc * lift : y
        }
    }
}

// Count deliberate reversals along the first stroke's dominant axis.
private struct Wiggle {
    private var origin: CGPoint?
    private var horizontal = true
    private var sign: CGFloat = 0
    private var extreme: CGFloat = 0
    private var turns = 0
    private var time = 0.0
    private var travel: CGFloat = 0

    mutating func sample(_ p: CGPoint, _ dt: Double) -> Move? {
        time += dt
        guard let origin, time <= 1.05 else {
            self = Wiggle()
            self.origin = p
            return nil
        }
        if sign == 0 {
            let dx = p.x - origin.x, dy = p.y - origin.y
            guard max(abs(dx), abs(dy)) >= 12 else { return nil }
            horizontal = abs(dx) > abs(dy)
            sign = (horizontal ? dx : dy) > 0 ? 1 : -1
            extreme = horizontal ? origin.x : origin.y
        }
        let value = horizontal ? p.x : p.y
        let delta = (value - extreme) * sign
        if delta > 0 {
            travel += delta
            extreme = value
        } else if delta <= -12 {
            turns += 1
            sign *= -1
            travel -= delta
            extreme = value
            if turns >= 3 {
                let reaction: Move = travel > time * 530 ? .dizzy : .love
                self = Wiggle()
                return reaction
            }
        }
        return nil
    }
}
