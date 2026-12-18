import SwiftUI

struct SpinePoint {
    var x: Double
    var y: Double
    var width: Double
}

struct SnakePose {
    var spine: [SpinePoint]
    var open: Bool
    var x: Double
    var y: Double
    var angle: Double
    var size: Double
    var tongue: Double
}

struct Rung {
    var along: Double
    var width: Double
    var tilt: Double
}

struct LadderPose {
    var x: Double
    var y: Double
    var angle: Double
    var swing: Double
    var length: Double
    var half: Double
    var rungs: [Rung]
}

func heading(of spine: [SpinePoint]) -> CGPoint {
    let x = spine[0].x - spine[3].x
    let y = spine[0].y - spine[3].y
    let length = max(hypot(x, y), 0.001)
    return CGPoint(x: x / length, y: y / length)
}

func sides(of spine: [SpinePoint]) -> (left: [CGPoint], right: [CGPoint]) {
    var left: [CGPoint] = []
    var right: [CGPoint] = []
    for (i, point) in spine.enumerated() {
        let before = spine[max(0, i - 1)]
        let after = spine[min(spine.count - 1, i + 1)]
        let dx = after.x - before.x
        let dy = after.y - before.y
        let length = max(hypot(dx, dy), 0.001)
        let outX = -dy / length * point.width
        let outY = dx / length * point.width
        left.append(CGPoint(x: point.x + outX, y: point.y + outY))
        right.append(CGPoint(x: point.x - outX, y: point.y - outY))
    }
    return (left, right)
}

extension Game {
    // snake
    func spine(_ head: Int, awake: Double) -> [SpinePoint] {
        let a = at(head)
        let b = at(snakes[head]!)
        let length = distance(a, b)
        let sideX = -(b.y - a.y) / length
        let sideY = (b.x - a.x) / length
        let bends = max(2, (length / 95).rounded())
        let flip = head % 2 == 0 ? -1.0 : 1.0
        let count = max(44, Int((length / 5).rounded()))

        return (0...count).map { i in
            let t = Double(i) / Double(count)

            let angle = 0.5 + t * .pi * 3.4
            let radius = mix(19, 3, t)
            let curledX = a.x - 5 + cos(angle) * radius
            let curledY = a.y + 7 + sin(angle) * radius * 0.82
            let curledWidth = 4.6 * (1 - t * 0.55)

            let sway = sin(t * .pi * bends) * 17 * flip * min(1, t * 5)
            let longX = mix(a.x, b.x, t) + sideX * sway
            let longY = mix(a.y, b.y, t) + sideY * sway
            let longWidth = 9.5 * sqrt(1 - t) + 1.3

            return SpinePoint(x: mix(curledX, longX, awake), y: mix(curledY, longY, awake), width: mix(curledWidth, longWidth, awake))
        }
    }

    func snakePose(_ head: Int, _ time: Double) -> SnakePose {
        let snake = snake[head]!
        let sleep = 1 - snake.awake
        var spine = spine(head, awake: snake.awake)
        if snake.lunge != 0 { stretch(&spine, by: snake.lunge * snake.reach) }
        if snake.bulge >= 0 { fatten(&spine, at: snake.bulge) }

        let x = spine[0].x
        let y = spine[0].y - snake.peek * 5 * sleep
        let facing = atan2(y - spine[3].y, x - spine[3].x) * 180 / .pi
        let looking = snake.peek * sleep * 16 * sin(time * 2.6 + Double(head))
        let sniffing = snake.peek > 0.4 && snake.awake < 0.5
        let flick = 2 + 7 * pow(abs(sin(time * 9 + Double(head))), 3)

        return SnakePose(
            spine: spine,
            open: snake.awake > 0.5 || snake.peek > 0.4,
            x: x,
            y: y,
            angle: facing + looking,
            size: (mix(0.8, 1.12, snake.awake) + snake.peek * 0.12) * (1 + abs(snake.chomp) * 0.12),
            tongue: sniffing ? flick : 8
        )
    }

    private func stretch(_ spine: inout [SpinePoint], by reach: Double) {
        let ahead = heading(of: spine)
        let neck = Double(spine.count) * 0.45
        for i in spine.indices {
            let pull = pow(max(0, 1 - Double(i) / neck), 2) * reach
            spine[i].x += ahead.x * pull
            spine[i].y += ahead.y * pull
        }
    }

    private func fatten(_ spine: inout [SpinePoint], at spot: Double) {
        let last = Double(spine.count - 1)
        let size = 0.95 * min(1, spot / 0.15, (1 - spot) / 0.15)
        for i in spine.indices {
            let away = Double(i) / last - spot
            spine[i].width *= 1 + size * exp(-away * away / 0.012)
        }
    }

    // ladder
    func ladderPose(_ foot: Int) -> LadderPose {
        let t = ladder[foot]!
        let a = at(foot)
        let b = at(ladders[foot]!)
        let full = distance(a, b)
        let swing = smooth(clamp(t / 0.55))
        let slide = overshoot(pow(clamp((t - 0.2) / 0.8), 1.4), by: 0.7)
        let length = mix(39, full, slide)
        let count = Int((full / 17).rounded())
        let gap = mix(13, full / Double(count), swing)

        var rungs: [Rung] = []
        for i in 1..<count {
            let along = Double(i) * gap
            let width = easeOut(clamp((length - along) / 13))
            if width > 0.05 {
                let tilt = (noise(Double(foot + i)) - 0.5) * 3 * width
                rungs.append(Rung(along: along, width: width, tilt: tilt))
            }
        }
        return LadderPose(
            x: a.x + 13 * (1 - swing),
            y: a.y + 25 * (1 - swing),
            angle: mix(atan2(-39, 4), atan2(b.y - a.y, b.x - a.x), swing),
            swing: swing,
            length: length,
            half: mix(8, 10, swing),
            rungs: rungs
        )
    }
}
