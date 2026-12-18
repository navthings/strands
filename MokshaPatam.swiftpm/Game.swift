import SwiftUI

// the board
let ladders = [10: 23, 17: 69, 20: 32, 22: 60, 27: 41, 28: 50, 37: 66, 45: 67, 46: 62, 54: 68]
let snakes = [12: 8, 16: 4, 24: 7, 29: 6, 44: 9, 52: 35, 55: 3, 61: 13, 63: 2, 72: 51]
let feet = ladders.keys.sorted(), heads = snakes.keys.sorted()
let moksha = 68
let names = [
    "birth", "illusion", "anger", "greed", "earth plane", "delusion", "vanity", "avarice", "desire",
    "purification", "gandharvas", "envy", "emptiness", "astral plane", "fantasy", "jealousy", "compassion", "joy",
    "karma", "charity", "atonement", "dharma", "heaven", "bad company", "good company", "sorrow", "selfless service",
    "true dharma", "adharma", "good tendencies", "holiness", "balance", "fragrance", "taste", "purgatory", "clarity",
    "wisdom", "prana", "apana", "vyana", "human plane", "agni", "human birth", "ignorance", "knowledge",
    "discernment", "saraswati", "yamuna", "ganga", "austerity", "earth", "violence", "water", "devotion",
    "ego", "om", "air", "fire", "truth", "good intellect", "bad intellect", "happiness", "darkness",
    "nature", "inner space", "bliss", "cosmic good", "moksha!", "brahma", "sattva", "rajas", "tamas",
]
func name(_ n: Int) -> String { names[n - 1] }

// everything is drawn on an 800 x 580 page
let page = CGSize(width: 800, height: 580)
let tileSize = 68.0, boardX = 20.0, boardY = 16.0, matX = 718.0, matY = 285.0

// middle of a square. rows go back and forth
func at(_ n: Int) -> CGPoint {
    let row = (n - 1) / 9, i = (n - 1) % 9
    return CGPoint(x: boardX + (Double(row % 2 == 1 ? 8 - i : i) + 0.5) * tileSize, y: boardY + (Double(7 - row) + 0.5) * tileSize)
}
func square(at p: CGPoint) -> Int? {
    let col = Int(floor((p.x - boardX) / tileSize)), row = 7 - Int(floor((p.y - boardY) / tileSize))
    guard 0...8 ~= col, 0...7 ~= row else { return nil }
    return row * 9 + (row % 2 == 1 ? 8 - col : col) + 1
}

enum Mood { case ok, scared, happy }

struct Pin {
    var x = 0.0, y = 0.0, sx = 1.0, sy = 1.0, lift = 0.0, turn = 0.0
}
struct Cowrie {
    var up: Bool, x: Double, y: Double, turn: Double
    var flip = 1.0, size = 1.0, lift = 0.0, lit = false
}
struct Bubble {
    var text: String, at: CGPoint, size = 0.75, opacity = 0.0
}
struct Puff {
    var x: Double, y: Double, angle: Double, r: Double, color: UInt32, t = 0.0
}
struct Tile: Equatable {
    var sx = 1.0, sy = 1.0, dy = 0.0, opacity = 1.0
}
struct Snake {
    var awake = 0.0, peek = 0.0, lunge = 0.0, chomp = 0.0, reach = 36.0, bulge = -1.0, turn = 0
}

@MainActor final class Game {
    // what the board draws
    var pos = 1, mood = Mood.ok, pin = Pin(), pinOpacity = 0.0
    var tiles = [Tile](repeating: Tile(opacity: 0), count: 72), picture: Image? // of all the squares
    var snake = Dictionary(uniqueKeysWithValues: heads.map { ($0, Snake()) })
    var ladder = Dictionary(uniqueKeysWithValues: feet.map { ($0, 0.0) })
    var cowries: [Cowrie] = []
    var matSize = 1.0, matOpacity = 0.0, cowrieOpacity = 0.0, ladderOpacity = 0.0, snakeOpacity = 0.0
    var puffs: [Int: Puff] = [:], shake = CGPoint.zero
    var bubble: Bubble?, tip: Int?, tipOpacity = 0.0
    var eating = 0

    var busy = true, turns = 0, climbed: [String] = [], fell: [String] = []
    var onEnd = {}, started = false
    var roll: (([Cowrie], [Cowrie]) async -> [Cowrie])? // on the table the shells really roll
    // the first game is scripted so everyone sees the snake and gets home in 6 throws
    private var script = [6, 3, 5, 2, 2, 2]
    private var up = [true, false, true, true, false, true]
    private var bubbleTurn = 0, tipTurn = 0, puffCount = 0

    init() {
        scatter()
        goHome()
    }

    // animation. f gets 0 to 1, once per frame
    private struct Tween { let start: Date, length: Double, step: (Double) -> Void, done: CheckedContinuation<Void, Never> }
    private var tweens: [Tween] = []

    func tween(_ ms: Double, _ step: @escaping (Double) -> Void) async {
        await withCheckedContinuation { tweens.append(Tween(start: .now, length: ms / 1000, step: step, done: $0)) }
    }
    func tick(_ now: Date) {
        for t in tweens { t.step(clamp(now.timeIntervalSince(t.start) / t.length)) }
        let over = tweens.filter { now.timeIntervalSince($0.start) >= $0.length }
        tweens.removeAll { now.timeIntervalSince($0.start) >= $0.length }
        over.forEach { $0.done.resume() }
    }
    func wait(_ ms: Double) async { try? await Task.sleep(for: .milliseconds(ms)) }
    func after(_ ms: Double = 0, _ go: @escaping () async -> Void) {
        Task { await wait(ms); await go() }
    }

    // the lotus pops in big, the board fills in behind it, then it hops onto square 1
    func start(test: String? = nil) async {
        let x = 400.0, y = 340.0, big = 2.9, home = at(1), length = 72 * 13 + 420.0
        await tween(620) { [self] q in
            pinOpacity = min(1, q * 3)
            pin = Pin(x: x, y: y, sx: big * pop(q), sy: big * pop(q))
        }
        await wait(500)
        after { [self] in
            await tween(length) { [self] q in
                for n in 0..<72 {
                    let e = easeOut(clamp((q * length - Double(n) * 13) / 420))
                    tiles[n].opacity = e
                    tiles[n].dy = (1 - e) * 18
                }
            }
        }
        await wait(320)
        await tween(240) { [self] q in
            let c = sin(q * .pi / 2)
            pin = Pin(x: x, y: y, sx: big * (1 + 0.12 * c), sy: big * (1 - 0.14 * c))
        }
        await tween(720) { [self] q in
            let e = smooth(q), size = mix(big, 1, e), stretch = max(0, 1 - q * 2)
            pin = Pin(x: mix(x, home.x, e), y: mix(y, home.y, e), sx: size * (1 - 0.08 * stretch), sy: size * (1 + 0.12 * stretch),
                      lift: sin(q * .pi) * 80, turn: sin(q * .pi) * -10)
        }
        puff(home)
        bounce(1)
        await land(home)
        goHome()
        after { [self] in await tween(450) { [self] in matOpacity = $0 } }
        after(100) { [self] in await tween(450) { [self] in cowrieOpacity = $0 } }
        after(250) { [self] in await tween(450) { [self] in ladderOpacity = $0 } }
        after(450) { [self] in await tween(450) { [self] in snakeOpacity = $0 } }
        await wait(950)
        say("you're a little bud. reach 68 to bloom")
        busy = false

        if let t = ["eat": (49, 3), "ladder": (7, 3), "end": (64, 4)][test ?? ""] {
            pos = t.0; script = [t.1]; turns = 5
            goHome()
            return say("test: tap the shells")
        }
        after(2600) { [self] in if pos == 1, !busy, turns == 0 { say("tap the shells to throw") } }
    }

    // one turn
    func play() async {
        if busy || pos == moksha { return }
        busy = true
        hush()
        var n = script.isEmpty ? 0 : script.removeFirst()
        while n == 0 { n = (0..<6).count { _ in Bool.random() } }
        turns += 1
        mood = .ok
        goHome()
        await toss(n)
        await wait(260)
        if pos + n > 72 {
            say("too far! you need \(72 - pos) or less")
            light(0)
            busy = false
            return
        }
        for k in 1...n {
            light(k)
            await hop(to: pos + 1)
            bounce(pos)
            await wait(70)
        }
        if let to = snakes[pos] {
            fell.append(name(pos))
            await eat(pos, to)
        } else if let to = ladders[pos] {
            let from = pos
            climbed.append(name(from))
            mood = .happy
            goHome()
            say(name(from) + "! a ladder")
            await wait(900)
            hush()
            await tween(800) { [self] q in ladder[from] = q }
            await wait(100)
            await climb(from, to)
            pos = to
            goHome()
        }
        say(name(pos))
        if pos == moksha { return await bloom() }
        await stir()
        light(0)
        busy = false
    }

    private func bloom() async {
        mood = .happy
        await tween(500) { [self] q in
            let s = 1 + sin(q * .pi) * 0.35
            goHome(sx: s, sy: s, lift: sin(q * .pi) * 16)
        }
        await wait(1200)
        say("these are the ones you missed")
        for h in heads where snake[h]!.awake == 0 {
            after { [self] in await rouse(h) }
            await wait(130)
        }
        await wait(1800)
        hush()
        onEnd()
    }

    // moving the lotus
    private func goHome(sx: Double = 1, sy: Double = 1, lift: Double = 0, turn: Double = 0) {
        pin = Pin(x: at(pos).x, y: at(pos).y, sx: sx, sy: sy, lift: lift, turn: turn)
    }
    private func land(_ p: CGPoint) async {
        await tween(240) { [self] q in
            let c = sin(q * .pi)
            pin = Pin(x: p.x, y: p.y, sx: 1 + 0.18 * c, sy: 1 - 0.15 * c)
        }
    }

    private func hop(to: Int) async {
        let a = at(pos), b = at(to), way = b.x > a.x ? 1.0 : b.x < a.x ? -1.0 : 0
        pos = to
        await tween(330) { [self] q in
            if q < 0.2 { // squash
                let c = sin(q / 0.2 * .pi / 2)
                pin = Pin(x: a.x, y: a.y, sx: 1 + 0.16 * c, sy: 1 - 0.16 * c)
            } else if q < 0.8 { // fly
                let t = (q - 0.2) / 0.6, e = smooth(t), stretch = max(0, 1 - t * 2.2)
                pin = Pin(x: mix(a.x, b.x, e), y: mix(a.y, b.y, e), sx: 1 - 0.1 * stretch, sy: 1 + 0.14 * stretch,
                          lift: sin(t * .pi) * 22, turn: way * 7 * sin(t * .pi))
            } else { // land
                let c = sin((q - 0.8) / 0.2 * .pi)
                pin = Pin(x: b.x, y: b.y, sx: 1 + 0.14 * c, sy: 1 - 0.12 * c)
            }
        }
        goHome()
    }

    private func climb(_ from: Int, _ to: Int) async {
        let a = at(from), b = at(to), length = hypot(b.x - a.x, b.y - a.y)
        await tween(200) { [self] q in
            let c = sin(q * .pi / 2)
            pin = Pin(x: a.x, y: a.y, sx: 1 + 0.16 * c, sy: 1 - 0.16 * c)
        }
        await tween(min(720, 320 + length * 1.1)) { [self] q in
            let e = easeOut(q), stretch = max(0, 1 - q * 1.6)
            pin = Pin(x: mix(a.x, b.x, e), y: mix(a.y, b.y, e), sx: 1 - 0.12 * stretch, sy: 1 + 0.18 * stretch, lift: sin(q * .pi) * 14)
        }
        puff(b, 0xFFF3D6)
        bounce(to)
        await tween(240) { [self] q in
            let c = sin(q * .pi)
            pin = Pin(x: b.x, y: b.y, sx: 1 + 0.16 * c, sy: 1 - 0.14 * c)
        }
    }

    // the snake wakes up, lunges, swallows you and drops you out of its tail
    private func eat(_ from: Int, _ to: Int) async {
        let head = at(from), tail = at(to)
        mood = .scared
        goHome()
        say(name(from) + "... a snake")
        await wait(900)
        hush()
        // back away, but stay on the board
        let s = spine(from, 1), ux = s[0].x - s[3].x, uy = s[0].y - s[3].y, ul = hypot(ux, uy)
        let fx = min(max(head.x + ux / ul * 56, boardX + 16), boardX + 9 * tileSize - 16)
        let fy = min(max(head.y + uy / ul * 56, boardY + 16), boardY + 8 * tileSize - 16)
        await tween(320) { [self] q in
            pin = Pin(x: mix(head.x, fx, smooth(q)), y: mix(head.y, fy, smooth(q)), lift: sin(q * .pi) * 16)
        }
        await rouse(from)
        await wait(350)
        snake[from]!.reach = hypot(fx - head.x, fy - head.y)
        eating = from
        await tween(220) { [self] q in snake[from]!.lunge = -0.2 * sin(q * .pi / 2) }
        await tween(170) { [self] q in
            snake[from]!.lunge = mix(-0.2, 1, q * q)
            if q > 0.5 { pin = Pin(x: fx, y: fy, sx: 1 - (q - 0.5) * 1.2, sy: 1 - (q - 0.5) * 1.2) }
        }
        pinOpacity = 0
        await tween(360) { [self] q in snake[from]!.chomp = sin(q * .pi * 2) * (1 - q) }
        await tween(320) { [self] q in snake[from]!.lunge = 1 - smooth(q) }
        after { [self] in
            let jolts = [CGPoint.zero, CGPoint(x: -4, y: 2), CGPoint(x: 3, y: -2), .zero]
            await tween(240) { [self] q in
                let i = min(2, Int(q * 3)), t = q * 3 - Double(i)
                shake = CGPoint(x: mix(jolts[i].x, jolts[i + 1].x, t), y: mix(jolts[i].y, jolts[i + 1].y, t))
            }
        }
        await wait(250)
        await tween(1700) { [self] q in // the lump
            snake[from]!.bulge = 0.03 + 0.94 * (q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2)
        }
        snake[from]!.bulge = -1
        eating = 0
        pos = to
        pin = Pin(x: tail.x, y: tail.y, sx: 0, sy: 0)
        pinOpacity = 1
        puff(tail, 0xE9DCC2, count: 5)
        bounce(to)
        await tween(420) { [self] q in
            let k = q < 0.6 ? q / 0.6 * 1.1 : mix(1.1, 1, (q - 0.6) / 0.4), left = 1 - easeOut(q)
            pin = Pin(x: tail.x - left * 10, y: tail.y, sx: k, sy: k, lift: sin(q * .pi) * 26, turn: left * -120)
        }
        mood = .ok
        await tween(500) { [self] q in goHome(turn: sin(q * .pi * 3) * 8 * (1 - q)) } // dizzy
        goHome()
    }

    // waking things up
    func rouse(_ n: Int, to: Double = 1) async {
        let from = snake[n]!.awake, id = snake[n]!.turn + 1
        snake[n]!.turn = id
        await tween(650) { [self] q in if snake[n]!.turn == id { snake[n]!.awake = mix(from, to, wakeUp(q)) } }
    }
    private func wakeUp(_ q: Double) -> Double { 1 + 2.2 * pow(q - 1, 3) + 1.2 * pow(q - 1, 2) }

    // snakes near you peek, then whatever is awake goes back to sleep
    private func stir() async {
        let me = at(pos)
        let near = heads.filter { snake[$0]!.awake < 0.5 && max(abs(at($0).x - me.x), abs(at($0).y - me.y)) <= tileSize * 2.01 }
        let awake = heads.filter { snake[$0]!.awake >= 0.5 }
        mood = .ok
        goHome()
        if !near.isEmpty {
            after { [self] in
                await tween(1900) { [self] q in
                    for (i, h) in near.enumerated() {
                        let t = q * 1900 - Double(i) * 70
                        snake[h]!.peek = easeOut(clamp(t / 380)) * (1 - smooth(clamp((t - 1250) / 450)))
                    }
                }
            }
            await wait(950)
        }
        for (i, n) in awake.enumerated() { after(Double(i) * 45) { [self] in await rouse(n, to: 0) } }
    }

    // the cowries
    private func scatter() {
        cowries = up.enumerated().map { i, u in
            Cowrie(up: u, x: matX + (i % 2 == 1 ? 30 : -30) + .random(in: -3...3), y: matY + Double(i / 2 - 1) * 86 + .random(in: -6...6), turn: .random(in: -32...32))
        }
    }
    private func light(_ count: Int) {
        var c = 0
        for i in cowries.indices {
            if cowries[i].up { c += 1 }
            cowries[i].lit = cowries[i].up && c <= count
            cowries[i].size = cowries[i].lit && c == count ? 1.14 : 1
        }
    }
    private func toss(_ n: Int) async {
        let old = cowries
        up = (0..<6).map { $0 < n }.shuffled()
        scatter()
        let new = cowries
        cowries = old
        await tween(120) { [self] q in for i in 0..<6 { cowries[i].size = 1 - 0.1 * sin(q * .pi) } }
        if let roll {
            cowries = await roll(old, new)
            return
        }

        let throwing = (0..<6).map { i in
            (delay: Double(i) * 0.07, flips: Double(4 + (new[i].up != old[i].up ? 1 : 0) + (Bool.random() ? 2 : 0)), height: Double.random(in: 46...70), way: Bool.random() ? 1.0 : -1.0)
        }
        await tween(950) { [self] q in
            for i in 0..<6 {
                let o = throwing[i], a = old[i], b = new[i], t = clamp((q - o.delay) / 0.65), e = 1 - pow(1 - t, 2)
                let lift = t < 0.75 ? sin(t / 0.75 * .pi) * o.height : sin((t - 0.75) / 0.25 * .pi) * 7
                let flip = t < 0.75 ? cos((1 - t / 0.75) * o.flips * .pi) : 1
                cowries[i] = Cowrie(up: flip >= 0 ? b.up : !b.up, x: mix(a.x, b.x, e), y: mix(a.y, b.y, e), turn: mix(a.turn, b.turn + o.way * 360, e),
                                    flip: flip, size: 1 + lift * 0.004 - (t > 0.75 && t < 0.82 ? 0.08 : 0), lift: lift)
            }
        }
        cowries = new
    }

    // little touches
    func squish() {
        if busy || pos == moksha { return }
        after { [self] in await tween(260) { [self] q in matSize = 1 - 0.05 * sin(q * .pi) * (1 - q * 0.4) } }
    }
    private func bounce(_ n: Int) {
        after { [self] in
            await tween(340) { [self] q in
                let f = sin(q * .pi * 2) * (1 - q) * 0.08
                tiles[n - 1] = Tile(sx: 1 - f * 0.6, sy: 1 - f, dy: f * 30)
            }
        }
    }
    private func puff(_ p: CGPoint, _ color: UInt32 = 0xFFF8EA, count: Int = 6) {
        for i in 0..<count {
            puffCount += 1
            let id = puffCount
            puffs[id] = Puff(x: p.x, y: p.y + 18, angle: Double(i) / Double(count) * 2 * .pi + 0.3, r: 4 + Double(i % 2) * 2, color: color)
            after { [self] in
                await tween(420) { [self] q in puffs[id]?.t = q }
                puffs[id] = nil
            }
        }
    }
    func say(_ text: String) {
        bubbleTurn += 1
        let id = bubbleTurn
        bubble = Bubble(text: text, at: at(pos))
        after { [self] in
            await tween(280) { [self] q in
                if bubbleTurn != id { return }
                bubble?.opacity = min(1, q * 3)
                bubble?.size = 0.75 + 0.25 * pop(q)
            }
        }
    }
    func hush() {
        bubbleTurn += 1
        let id = bubbleTurn
        after { [self] in
            await tween(150) { [self] q in if bubbleTurn == id { bubble?.opacity = 1 - q } }
            if bubbleTurn == id { bubble = nil }
        }
    }
    func showTip(_ n: Int) {
        tipTurn += 1
        let id = tipTurn, from = tipOpacity
        tip = n
        after { [self] in
            await tween(200) { [self] q in if tipTurn == id { tipOpacity = mix(from, 1, q) } }
            await wait(1400)
            await tween(200) { [self] q in if tipTurn == id { tipOpacity = 1 - q } }
        }
    }

    // the middle line of a snake and how fat it is. t 0 is curled up asleep, 1 is stretched out
    func spine(_ n: Int, _ t: Double) -> [SIMD3<Double>] {
        let a = at(n), b = at(snakes[n]!), length = hypot(b.x - a.x, b.y - a.y)
        let nx = -(b.y - a.y) / length, ny = (b.x - a.x) / length
        let waves = max(2, (length / 95).rounded()), side = n % 2 == 1 ? 1.0 : -1.0, count = max(44, Int((length / 5).rounded()))
        return (0...count).map { i in
            let k = Double(i) / Double(count), turn = 0.5 + k * .pi * 3.4, r = mix(19, 3, k)
            let s = sin(k * .pi * waves) * 17 * side * min(1, k * 5)
            return SIMD3(mix(a.x - 5 + cos(turn) * r, a.x + (b.x - a.x) * k + nx * s, t),
                         mix(a.y + 7 + sin(turn) * r * 0.82, a.y + (b.y - a.y) * k + ny * s, t),
                         mix(4.6 * (1 - k * 0.55), 9.5 * pow(1 - k, 0.5) + 1.3, t))
        }
    }

    // folded up in its square, then it swings round to face where it goes and slides out
    func ladderPose(_ n: Int) -> (x: Double, y: Double, angle: Double, swing: Double, grown: Double, half: Double, rungs: [(d: Double, w: Double, wonk: Double)]) {
        let q = ladder[n]!, a = at(n), b = at(ladders[n]!), length = hypot(b.x - a.x, b.y - a.y)
        let swing = smooth(clamp(q / 0.55)), s = pow(clamp((q - 0.2) / 0.8), 1.4) - 1
        let slide = 1 + 1.7 * s * s * s + 0.7 * s * s // goes a tiny bit too far, then settles
        let angle = mix(atan2(-39, 4), atan2(b.y - a.y, b.x - a.x), swing), grown = mix(39, length, slide)
        let count = Int((length / 17).rounded()), gap = mix(13, length / Double(count), swing)
        let rungs = (1..<count).map { i in
            let d = Double(i) * gap, w = easeOut(clamp((grown - d) / 13))
            return (d, w, (rnd(Double(n + i)) - 0.5) * 3 * w)
        }
        return (a.x + 13 * (1 - swing), a.y + 25 * (1 - swing), angle, swing, grown, mix(8, 10, swing), rungs.filter { $0.1 > 0.05 })
    }

    // where the body and head are right now
    func snakePose(_ n: Int, _ time: Double) -> (spine: [SIMD3<Double>], open: Bool, x: Double, y: Double, angle: Double, size: Double, tongue: Double) {
        let s = snake[n]!, t = s.awake, peek = s.peek
        var p = spine(n, t)
        let last = Double(p.count - 1)
        if s.lunge != 0 {
            let ux = p[0].x - p[3].x, uy = p[0].y - p[3].y, ul = max(hypot(ux, uy), 0.001)
            for k in p.indices {
                let f = pow(max(0, 1 - Double(k) / (Double(p.count) * 0.45)), 2) * s.lunge * s.reach
                p[k].x += ux / ul * f
                p[k].y += uy / ul * f
            }
        }
        if s.bulge >= 0 {
            for k in p.indices {
                let d = Double(k) / last - s.bulge
                p[k].z *= 1 + 0.95 * min(1, s.bulge / 0.15, (1 - s.bulge) / 0.15) * exp(-d * d / 0.012)
            }
        }
        let y = p[0].y - peek * 5 * (1 - t)
        return (p, t > 0.5 || peek > 0.4, p[0].x, y,
                atan2(y - p[3].y, p[0].x - p[3].x) * 180 / .pi + peek * (1 - t) * 16 * sin(time * 2.6 + Double(n)),
                (mix(0.8, 1.12, t) + peek * 0.12) * (1 + abs(s.chomp) * 0.12),
                peek > 0.4 && t < 0.5 ? 2 + 7 * pow(abs(sin(time * 9 + Double(n))), 3) : 8)
    }
}
