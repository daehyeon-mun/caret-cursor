import Foundation

enum Move: String, CaseIterable {
    case idle, walk, run, tap, wink, jump, drag, roll, dizzy, love, sit, stretch, sleep, wake, fart, play

    fileprivate var duration: Double? {
        switch self {
        case .tap: return 0.5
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

final class Motion {
    private(set) var center = CGPoint(x: 0, y: 0)
    private(set) var move = Move.idle
    private(set) var elapsed = 0.0
    private(set) var facing: CGFloat = 0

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
        elapsed += dt
        let rate = max(dt, 0.001)
        speed += (min(3000, distance / rate) - speed) * (1 - exp(-rate * 14))
        let direction = moving ? max(-1, min(1, dx / (rate * 100))) : 0
        facing += (direction - facing) * (1 - exp(-rate * (moving ? 11 : 5)))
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
            start(clicks & 1 != 0 ? .tap : clicks & 2 != 0 ? .wink : .jump)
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
        center.x = axis(center.x, target.x, screen.origin.x, maxX)
        center.y = axis(center.y, target.y, screen.origin.y, maxY)
        // A fast approach can use up the horizontal clearance before the turn finishes.
        let dx = center.x - p.x
        if hypot(dx, center.y - p.y) < margin && screen.size.height >= 4 * margin {
            let lift = sqrt(margin * margin - dx * dx)
            let y = p.y + arc * lift
            center.y = y < screen.origin.y + margin || y > maxY - margin ? p.y - arc * lift : y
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
