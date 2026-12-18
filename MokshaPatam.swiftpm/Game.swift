import SwiftUI

@MainActor final class Game {
    var pos = 1
    var mood = Mood.ok
    var turns = 0
    var busy = true
    var started = false
    var climbed: [String] = []
    var fell: [String] = []
    var onEnd = {}
    var roll: (([Cowrie], [Cowrie]) async -> [Cowrie])?

    // drawn
    var pin = Pin()
    var tiles = [Tile](repeating: Tile(opacity: 0), count: 72)
    var tilesPicture: Image?
    var snake: [Int: Snake] = [:]
    var ladder: [Int: Double] = [:]
    var cowries: [Cowrie] = []
    var puffs: [Int: Puff] = [:]
    var bubble: Bubble?
    var tip: Int?
    var eating = 0
    var matSize = 1.0
    var shake = CGPoint.zero

    // opacity
    var pinOpacity = 0.0
    var matOpacity = 0.0
    var cowrieOpacity = 0.0
    var ladderOpacity = 0.0
    var snakeOpacity = 0.0
    var tipOpacity = 0.0

    private var firstThrows = [6, 3, 5, 2, 2, 2]
    private var facesUp = [true, false, true, true, false, true]
    private var tweens: [Tween] = []
    private var bubbleCount = 0
    private var tipCount = 0
    private var puffCount = 0

    init() {
        for head in heads { snake[head] = Snake() }
        for foot in feet { ladder[foot] = 0 }
        scatterCowries()
        restPin()
    }

    // animation
    private struct Tween {
        let start = Date.now
        let seconds: Double
        let step: (Double) -> Void
        let done: CheckedContinuation<Void, Never>
    }

    func tween(_ milliseconds: Double, _ step: @escaping (Double) -> Void) async {
        await withCheckedContinuation { done in
            tweens.append(Tween(seconds: milliseconds / 1000, step: step, done: done))
        }
    }

    func tick(_ now: Date) {
        var running: [Tween] = []
        var finished: [Tween] = []
        for tween in tweens {
            let passed = now.timeIntervalSince(tween.start)
            tween.step(clamp(passed / tween.seconds))
            if passed < tween.seconds { running.append(tween) } else { finished.append(tween) }
        }
        tweens = running
        for tween in finished { tween.done.resume() }
    }

    func wait(_ milliseconds: Double) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }

    func after(_ milliseconds: Double = 0, _ action: @escaping () async -> Void) {
        Task {
            await wait(milliseconds)
            await action()
        }
    }

    // opening
    func start(test: String? = nil) async {
        let middle = CGPoint(x: 400, y: 340)
        let big = 2.9
        await tween(620) { [self] t in
            let size = big * overshoot(t, by: 1.4)
            pinOpacity = min(1, t * 3)
            movePin(middle, wide: size, tall: size)
        }
        await wait(500)
        after { [self] in await showTiles() }
        await wait(320)
        await jump(from: middle, size: big)
        await showPieces()
        say("you're a little bud. reach 68 to bloom")
        busy = false

        if let test, setUp(test) { return }
        after(2600) { [self] in
            if pos == 1, !busy, turns == 0 { say("tap the shells to throw") }
        }
    }

    private func showTiles() async {
        let length = 72 * 13 + 420.0
        await tween(length) { [self] t in
            for i in 0..<72 {
                let shown = easeOut(clamp((t * length - Double(i) * 13) / 420))
                tiles[i].opacity = shown
                tiles[i].drop = (1 - shown) * 18
            }
        }
    }

    private func jump(from middle: CGPoint, size big: Double) async {
        let home = at(1)
        await tween(240) { [self] t in
            let squash = sin(t * .pi / 2)
            movePin(middle, wide: big * (1 + 0.12 * squash), tall: big * (1 - 0.14 * squash))
        }
        await tween(720) { [self] t in
            let size = mix(big, 1, smooth(t))
            let stretch = max(0, 1 - t * 2)
            let arc = sin(t * .pi)
            movePin(mix(middle, home, smooth(t)), wide: size * (1 - 0.08 * stretch), tall: size * (1 + 0.12 * stretch), lift: arc * 80, turn: arc * -10)
        }
        puff(home)
        bounce(1)
        await landPin(wide: 0.18, tall: 0.15)
    }

    private func showPieces() async {
        after { [self] in await tween(450) { [self] t in matOpacity = t } }
        after(100) { [self] in await tween(450) { [self] t in cowrieOpacity = t } }
        after(250) { [self] in await tween(450) { [self] t in ladderOpacity = t } }
        after(450) { [self] in await tween(450) { [self] t in snakeOpacity = t } }
        await wait(950)
    }

    private func setUp(_ test: String) -> Bool {
        switch test {
        case "eat": (pos, firstThrows) = (49, [3])
        case "ladder": (pos, firstThrows) = (7, [3])
        case "end": (pos, firstThrows) = (64, [4])
        default: return false
        }
        turns = 5
        restPin()
        say("test: tap the shells")
        return true
    }

    // turn
    func play() async {
        if busy || pos == moksha { return }
        busy = true
        turns += 1
        mood = .ok
        hush()
        restPin()

        let steps = pickThrow()
        await throwCowries(steps)
        await wait(260)
        if pos + steps > 72 {
            say("too far! you need \(72 - pos) or less")
            light(0)
            busy = false
            return
        }

        for step in 1...steps {
            light(step)
            await hop()
            bounce(pos)
            await wait(70)
        }

        if snakes[pos] != nil {
            await fall()
        } else if ladders[pos] != nil {
            await climb()
        }
        say(name(pos))
        if pos == moksha { return await bloom() }

        await wakeNeighbours()
        light(0)
        busy = false
    }

    private func pickThrow() -> Int {
        if !firstThrows.isEmpty { return firstThrows.removeFirst() }
        var count = 0
        while count == 0 {
            count = (0..<6).count { _ in Bool.random() }
        }
        return count
    }

    private func bloom() async {
        mood = .happy
        await tween(500) { [self] t in
            let size = 1 + sin(t * .pi) * 0.35
            movePin(at(pos), wide: size, tall: size, lift: sin(t * .pi) * 16)
        }
        await wait(1200)
        say("these are the ones you missed")
        for head in heads where snake[head]!.awake == 0 {
            after { [self] in await wake(head) }
            await wait(130)
        }
        await wait(1800)
        hush()
        onEnd()
    }

    // lotus
    private func movePin(_ point: CGPoint, wide: Double = 1, tall: Double = 1, lift: Double = 0, turn: Double = 0) {
        pin = Pin(x: point.x, y: point.y, wide: wide, tall: tall, lift: lift, turn: turn)
    }

    private func restPin() {
        movePin(at(pos))
    }

    private func landPin(wide: Double, tall: Double) async {
        await tween(240) { [self] t in
            let squash = sin(t * .pi)
            movePin(at(pos), wide: 1 + wide * squash, tall: 1 - tall * squash)
        }
        restPin()
    }

    private func hop() async {
        let from = at(pos)
        pos += 1
        let to = at(pos)
        let lean = to.x > from.x ? 7.0 : to.x < from.x ? -7.0 : 0

        await tween(330) { [self] t in
            if t < 0.2 {
                let squash = sin(t / 0.2 * .pi / 2)
                movePin(from, wide: 1 + 0.16 * squash, tall: 1 - 0.16 * squash)
            } else if t < 0.8 {
                let fly = (t - 0.2) / 0.6
                let stretch = max(0, 1 - fly * 2.2)
                let arc = sin(fly * .pi)
                movePin(mix(from, to, smooth(fly)), wide: 1 - 0.1 * stretch, tall: 1 + 0.14 * stretch, lift: arc * 22, turn: arc * lean)
            } else {
                let squash = sin((t - 0.8) / 0.2 * .pi)
                movePin(to, wide: 1 + 0.14 * squash, tall: 1 - 0.12 * squash)
            }
        }
        restPin()
    }

    // ladder
    private func climb() async {
        let foot = pos
        let top = ladders[foot]!
        climbed.append(name(foot))
        mood = .happy
        restPin()
        say(name(foot) + "! a ladder")
        await wait(900)
        hush()
        await tween(800) { [self] t in ladder[foot] = t }
        await wait(100)
        await zip(from: at(foot), to: at(top))
        pos = top
        puff(at(top), 0xFFF3D6)
        bounce(top)
        await landPin(wide: 0.16, tall: 0.14)
    }

    private func zip(from: CGPoint, to: CGPoint) async {
        await tween(200) { [self] t in
            let squash = sin(t * .pi / 2)
            movePin(from, wide: 1 + 0.16 * squash, tall: 1 - 0.16 * squash)
        }
        await tween(min(720, 320 + distance(from, to) * 1.1)) { [self] t in
            let stretch = max(0, 1 - t * 1.6)
            movePin(mix(from, to, easeOut(t)), wide: 1 - 0.12 * stretch, tall: 1 + 0.18 * stretch, lift: sin(t * .pi) * 14)
        }
    }

    // snake
    private func fall() async {
        let head = pos
        fell.append(name(head))
        mood = .scared
        restPin()
        say(name(head) + "... a snake")
        await wait(900)
        hush()

        let hiding = await backAway(from: head)
        await wake(head)
        await wait(350)
        await bite(head, at: hiding)
        await swallow(head)
        await popOut(at: snakes[head]!)
    }

    private func backAway(from head: Int) async -> CGPoint {
        let start = at(head)
        let ahead = heading(of: spine(head, awake: 1))
        let edges = boardBox.insetBy(dx: 16, dy: 16)
        let spot = CGPoint(
            x: min(max(start.x + ahead.x * 56, edges.minX), edges.maxX),
            y: min(max(start.y + ahead.y * 56, edges.minY), edges.maxY)
        )
        await tween(320) { [self] t in
            movePin(mix(start, spot, smooth(t)), lift: sin(t * .pi) * 16)
        }
        return spot
    }

    private func bite(_ head: Int, at spot: CGPoint) async {
        snake[head]!.reach = distance(at(head), spot)
        eating = head
        await tween(220) { [self] t in
            snake[head]!.lunge = -0.2 * sin(t * .pi / 2)
        }
        await tween(170) { [self] t in
            snake[head]!.lunge = mix(-0.2, 1, t * t)
            if t > 0.5 {
                let size = 1 - (t - 0.5) * 1.2
                movePin(spot, wide: size, tall: size)
            }
        }
        pinOpacity = 0
        await tween(360) { [self] t in
            snake[head]!.chomp = sin(t * .pi * 2) * (1 - t)
        }
        await tween(320) { [self] t in
            snake[head]!.lunge = 1 - smooth(t)
        }
    }

    private func swallow(_ head: Int) async {
        after { [self] in await shakeBoard() }
        await wait(250)
        await tween(1700) { [self] t in
            snake[head]!.bulge = 0.03 + 0.94 * easeInOut(t)
        }
        snake[head]!.bulge = -1
        eating = 0
    }

    private func shakeBoard() async {
        let jolts = [CGPoint.zero, CGPoint(x: -4, y: 2), CGPoint(x: 3, y: -2), .zero]
        await tween(240) { [self] t in
            let i = min(2, Int(t * 3))
            shake = mix(jolts[i], jolts[i + 1], t * 3 - Double(i))
        }
    }

    private func popOut(at tail: Int) async {
        pos = tail
        let spot = at(tail)
        movePin(spot, wide: 0, tall: 0)
        pinOpacity = 1
        puff(spot, 0xE9DCC2, count: 5)
        bounce(tail)
        await tween(420) { [self] t in
            let size = t < 0.6 ? t / 0.6 * 1.1 : mix(1.1, 1, (t - 0.6) / 0.4)
            let left = 1 - easeOut(t)
            movePin(CGPoint(x: spot.x - left * 10, y: spot.y), wide: size, tall: size, lift: sin(t * .pi) * 26, turn: left * -120)
        }
        mood = .ok
        await tween(500) { [self] t in
            movePin(spot, turn: sin(t * .pi * 3) * 8 * (1 - t))
        }
        restPin()
    }

    // waking
    func wake(_ head: Int, to end: Double = 1) async {
        snake[head]!.wakeups += 1
        let id = snake[head]!.wakeups
        let start = snake[head]!.awake
        await tween(650) { [self] t in
            if snake[head]!.wakeups == id {
                snake[head]!.awake = mix(start, end, overshoot(t, by: 1.2))
            }
        }
    }

    private func wakeNeighbours() async {
        let here = at(pos)
        let near = heads.filter { head in
            let there = at(head)
            let away = max(abs(there.x - here.x), abs(there.y - here.y))
            return snake[head]!.awake < 0.5 && away <= tileSize * 2.01
        }
        let awake = heads.filter { snake[$0]!.awake >= 0.5 }
        mood = .ok
        restPin()

        if !near.isEmpty {
            after { [self] in await peek(near) }
            await wait(950)
        }
        for (i, head) in awake.enumerated() {
            after(Double(i) * 45) { [self] in await wake(head, to: 0) }
        }
    }

    private func peek(_ near: [Int]) async {
        await tween(1900) { [self] t in
            for (i, head) in near.enumerated() {
                let time = t * 1900 - Double(i) * 70
                let up = easeOut(clamp(time / 380))
                let down = smooth(clamp((time - 1250) / 450))
                snake[head]!.peek = up * (1 - down)
            }
        }
    }

    // cowries
    private func scatterCowries() {
        cowries = (0..<6).map { i in
            let side = i % 2 == 0 ? -30.0 : 30.0
            let row = Double(i / 2 - 1) * 86
            return Cowrie(
                up: facesUp[i],
                x: matX + side + .random(in: -3...3),
                y: matY + row + .random(in: -6...6),
                turn: .random(in: -32...32)
            )
        }
    }

    private func light(_ count: Int) {
        var seen = 0
        for i in cowries.indices {
            if cowries[i].up { seen += 1 }
            cowries[i].lit = cowries[i].up && seen <= count
            cowries[i].size = cowries[i].lit && seen == count ? 1.14 : 1
        }
    }

    private func throwCowries(_ count: Int) async {
        let old = cowries
        facesUp = (0..<6).map { $0 < count }.shuffled()
        scatterCowries()
        let new = cowries
        cowries = old

        await tween(120) { [self] t in
            for i in 0..<6 { cowries[i].size = 1 - 0.1 * sin(t * .pi) }
        }
        if let roll {
            cowries = await roll(old, new)
        } else {
            await flipCowries(from: old, to: new)
        }
    }

    private struct Flip {
        let delay: Double
        let turns: Double
        let height = Double.random(in: 46...70)
        let spin = Bool.random() ? 360.0 : -360.0
    }

    private func flipCowries(from old: [Cowrie], to new: [Cowrie]) async {
        let flips = (0..<6).map { i in
            let changed = new[i].up != old[i].up
            let turns = (changed ? 5 : 4) + (Bool.random() ? 2 : 0)
            return Flip(delay: Double(i) * 0.07, turns: Double(turns))
        }
        await tween(950) { [self] t in
            for i in 0..<6 {
                cowries[i] = flying(flips[i], clamp((t - flips[i].delay) / 0.65), from: old[i], to: new[i])
            }
        }
        cowries = new
    }

    private func flying(_ flip: Flip, _ t: Double, from a: Cowrie, to b: Cowrie) -> Cowrie {
        let landed = t >= 0.75
        let air = t / 0.75
        let along = 1 - pow(1 - t, 2)
        let face = landed ? 1 : cos((1 - air) * flip.turns * .pi)
        let lift = landed ? sin((t - 0.75) / 0.25 * .pi) * 7 : sin(air * .pi) * flip.height
        let squash = t > 0.75 && t < 0.82 ? 0.08 : 0
        return Cowrie(
            up: face >= 0 ? b.up : !b.up,
            x: mix(a.x, b.x, along),
            y: mix(a.y, b.y, along),
            turn: mix(a.turn, b.turn + flip.spin, along),
            flip: face,
            size: 1 + lift * 0.004 - squash,
            lift: lift
        )
    }

    // effects
    func squish() {
        if busy || pos == moksha { return }
        after { [self] in
            await tween(260) { [self] t in
                matSize = 1 - 0.05 * sin(t * .pi) * (1 - t * 0.4)
            }
        }
    }

    private func bounce(_ square: Int) {
        after { [self] in
            await tween(340) { [self] t in
                let press = sin(t * .pi * 2) * (1 - t) * 0.08
                tiles[square - 1] = Tile(wide: 1 - press * 0.6, tall: 1 - press, drop: press * 30)
            }
        }
    }

    private func puff(_ point: CGPoint, _ color: Hex = 0xFFF8EA, count: Int = 6) {
        for i in 0..<count {
            puffCount += 1
            let id = puffCount
            let angle = Double(i) / Double(count) * 2 * .pi + 0.3
            puffs[id] = Puff(x: point.x, y: point.y + 18, angle: angle, r: i % 2 == 0 ? 4 : 6, color: color)
            after { [self] in
                await tween(420) { [self] t in puffs[id]?.t = t }
                puffs[id] = nil
            }
        }
    }

    // talking
    func say(_ text: String) {
        bubbleCount += 1
        let id = bubbleCount
        bubble = Bubble(text: text, at: at(pos))
        after { [self] in
            await tween(280) { [self] t in
                if bubbleCount != id { return }
                bubble?.opacity = min(1, t * 3)
                bubble?.size = 0.75 + 0.25 * overshoot(t, by: 1.4)
            }
        }
    }

    func hush() {
        bubbleCount += 1
        let id = bubbleCount
        after { [self] in
            await tween(150) { [self] t in
                if bubbleCount == id { bubble?.opacity = 1 - t }
            }
            if bubbleCount == id { bubble = nil }
        }
    }

    func showTip(_ square: Int) {
        tipCount += 1
        let id = tipCount
        let start = tipOpacity
        tip = square
        after { [self] in
            await tween(200) { [self] t in
                if tipCount == id { tipOpacity = mix(start, 1, t) }
            }
            await wait(1400)
            await tween(200) { [self] t in
                if tipCount == id { tipOpacity = 1 - t }
            }
        }
    }
}
