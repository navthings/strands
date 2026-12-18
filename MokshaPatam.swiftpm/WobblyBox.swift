import SwiftUI

// fallen
struct WobblyBox: View {
    let words: Words
    let scale: Double
    let started: Date
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = still ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let since = still ? 99 : timeline.date.timeIntervalSince(started)
            Canvas { ctx, size in
                ctx.moved(0.37 * scale, 0.34 * scale, scale: 1025.26 / 1200 * scale, 252.32 / 295 * scale)
                    .fill(wobblyBox(time * 0.15), ink)
                words.draw(ctx.moved(size.width / 2, size.height / 2), since: since, time: time, fade: 0.05, length: 0.4, glow: true)
            }
            .padding(-26 * scale)
        }
        .frame(width: 974 * scale, height: 201 * scale)
    }
}

private struct Ripple {
    let bumps: Double
    let speed: Double
    let offset: Double
    let size: Double

    init(_ i: Int) {
        func random(_ seed: Int) -> Double {
            let x = sin(7 * 12.9898 + Double(seed) * 78.233) * 43758.5453
            return x - floor(x)
        }
        bumps = 1 + floor(random(i) * 5)
        speed = (0.1 + random(i + 10) * 0.25) * (random(i + 20) < 0.5 ? -1 : 1)
        offset = random(i + 30) * .pi * 2
        size = 1 / Double(i + 1)
    }

    func height(_ t: Double, _ time: Double) -> Double {
        size * sin(t * .pi * 2 * bumps + offset + time * speed * .pi * 2)
    }
}

private let ripples = (0..<4).map(Ripple.init)

func wobblyBox(_ time: Double) -> Path {
    let box = CGRect(x: 30, y: 30, width: 1140, height: 235)
    let total = ripples.reduce(0) { $0 + $1.size }
    let count = 36
    let points = (0..<count).map { i in
        let t = Double(i) / Double(count)
        let edge = pointOnEdge(of: box, corner: 45, t)
        let push = ripples.reduce(0) { $0 + $1.height(t, time) } / total * 19
        let dx = edge.x - box.midX
        let dy = edge.y - box.midY
        let length = hypot(dx, dy)
        return CGPoint(x: edge.x + dx / length * push, y: edge.y + dy / length * push)
    }

    var path = Path()
    path.move(to: points[0])
    for i in 0..<count {
        let before = points[(i + count - 1) % count]
        let from = points[i]
        let to = points[(i + 1) % count]
        let after = points[(i + 2) % count]
        path.addCurve(
            to: to,
            control1: CGPoint(x: from.x + (to.x - before.x) / 6, y: from.y + (to.y - before.y) / 6),
            control2: CGPoint(x: to.x - (after.x - from.x) / 6, y: to.y - (after.y - from.y) / 6)
        )
    }
    path.closeSubpath()
    return path
}

private func pointOnEdge(of box: CGRect, corner: Double, _ t: Double) -> CGPoint {
    let inside = box.insetBy(dx: corner, dy: corner)
    let curve = corner * .pi / 2
    var left = t * (2 * inside.width + 2 * inside.height + 4 * curve)

    func turn(_ x: Double, _ y: Double, from start: Double) -> CGPoint {
        CGPoint(x: x + corner * cos(start + left / corner), y: y + corner * sin(start + left / corner))
    }

    if left < inside.width { return CGPoint(x: inside.minX + left, y: box.minY) }
    left -= inside.width
    if left < curve { return turn(inside.maxX, inside.minY, from: -.pi / 2) }
    left -= curve
    if left < inside.height { return CGPoint(x: box.maxX, y: inside.minY + left) }
    left -= inside.height
    if left < curve { return turn(inside.maxX, inside.maxY, from: 0) }
    left -= curve
    if left < inside.width { return CGPoint(x: inside.maxX - left, y: box.maxY) }
    left -= inside.width
    if left < curve { return turn(inside.minX, inside.maxY, from: .pi / 2) }
    left -= curve
    if left < inside.height { return CGPoint(x: box.minX, y: inside.maxY - left) }
    left -= inside.height
    return turn(inside.minX, inside.minY, from: .pi)
}
