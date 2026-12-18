import SwiftUI

struct BoardView: View {
    let game: Game
    @State private var pressed = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.displayScale) private var pixels

    var body: some View {
        GeometryReader { geo in
            let size = geo.size, scale = min(size.width, (size.height - 50) * 1.379) / page.width
            let corner = CGPoint(x: (size.width - page.width * scale) / 2, y: (size.height - page.height * scale - 17) / 2)
            TimelineView(.animation) { time in
                Canvas { ctx, _ in
                    game.tick(time.date)
                    game.draw(ctx.moved(corner.x, corner.y, scale: scale), still ? 0 : time.date.timeIntervalSinceReferenceDate)
                }
            }
            .onChange(of: scale * pixels, initial: true) { game.takePicture(scale * pixels) }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { touch in
                    if !pressed, onMat(touch.startLocation, corner, scale) { game.squish() }
                    pressed = true
                }
                .onEnded { touch in
                    pressed = false
                    if hypot(touch.translation.width, touch.translation.height) > 20 { return }
                    if onMat(touch.location, corner, scale) {
                        Task { await game.play() }
                    } else if let n = square(at: onPage(touch.location, corner, scale)) {
                        game.showTip(n)
                    }
                })
        }
        .background {
            Group {
                Button("throw", action: throwShells).keyboardShortcut(.space, modifiers: [])
                Button("throw", action: throwShells).keyboardShortcut(.return, modifiers: [])
            }
            .opacity(0)
        }
        .accessibilityElement()
        .accessibilityLabel("Paper-cut board with sleeping snakes")
    }

    private func throwShells() {
        game.squish()
        Task { await game.play() }
    }
    private func onPage(_ p: CGPoint, _ corner: CGPoint, _ scale: Double) -> CGPoint {
        CGPoint(x: (p.x - corner.x) / scale, y: (p.y - corner.y) / scale)
    }
    private func onMat(_ p: CGPoint, _ corner: CGPoint, _ scale: Double) -> Bool {
        mat.contains(onPage(p, corner, scale))
    }
}

// shapes that never change
let mat = CGRect(x: matX - 72, y: matY - 150, width: 144, height: 300)
let matPaper = Path(torn: mat, steps: 9, wonk: 5, { Double($0 * 9 + $1) }, { Double($0 * 13 + $1 + 50) })
let tilePapers = (1...72).map { n in
    let p = at(n), h = tileSize / 2 - 2.5
    return Path(torn: CGRect(x: p.x - h, y: p.y - h, width: h * 2, height: h * 2), steps: 5, wonk: 4.4,
                { Double(n * 31 + $0 * 7 + $1) }, { Double(n * 17 + $0 * 5 + $1 + 90) })
}

extension Game {
    func draw(_ page: GraphicsContext, _ time: Double) {
        let ctx = page.moved(shake.x, shake.y)
        drawTiles(ctx)
        for n in feet { drawLadder(ctx.faded(ladderOpacity), n) }
        // awake snakes go on top
        let order = heads.sorted { (snake[$0]!.awake, $0) < (snake[$1]!.awake, $1) }
        for n in order where n != eating { drawSnake(ctx.faded(snakeOpacity), n, time) }

        let m = ctx.scaled(matSize, matSize, around: matX, matY)
        drawMat(m.faded(matOpacity))
        for c in cowries { drawCowrie(m.faded(cowrieOpacity), c) }
        for p in puffs.values { drawPuff(ctx, p) }
        drawPin(ctx.faded(pinOpacity), time)
        if eating > 0 { drawSnake(ctx, eating, time) }
        if let tip, tipOpacity > 0 { drawTip(ctx.faded(tipOpacity), tip) }
        if let bubble { drawBubble(ctx, bubble) }
    }

    // drawing 72 squares every frame is slow, so draw them once and reuse the picture
    func takePicture(_ scale: Double) {
        let squares = ImageRenderer(content: Canvas { [self] ctx, _ in for n in 1...72 { drawTile(ctx, n) } }.frame(width: page.width, height: page.height))
        squares.scale = scale
        picture = squares.uiImage.map { Image(uiImage: $0) }
    }

    private func drawTiles(_ ctx: GraphicsContext) {
        guard let picture else { return }
        func square(_ n: Int) -> CGRect { CGRect(x: at(n).x - tileSize / 2, y: at(n).y - tileSize / 2, width: tileSize, height: tileSize) }
        let moving = (1...72).filter { tiles[$0 - 1] != Tile() }
        var rest = ctx
        if !moving.isEmpty { rest.clip(to: Path { p in moving.forEach { p.addRect(square($0)) } }, options: .inverse) }
        if moving.count < 72 { rest.draw(picture, in: CGRect(origin: .zero, size: page)) }
        for n in moving where tiles[n - 1].opacity > 0 {
            let t = tiles[n - 1]
            var c = ctx.faded(t.opacity).scaled(t.sx, t.sy, around: at(n).x, at(n).y, dy: t.dy)
            c.clip(to: Path(square(n)))
            c.draw(picture, in: CGRect(origin: .zero, size: page))
        }
    }

    private func drawTile(_ c: GraphicsContext, _ n: Int) {
        let p = at(n), row = (n - 1) / 9, col = Int((p.x - boardX) / tileSize), dark = (row + col) % 2 == 1, home = n == moksha
        c.fill(tilePapers[n - 1], home ? orange : dark ? rowColors[row] : tint(rowColors[row]))
        if let icon = icons[n] {
            let hasLadder = ladders[n] != nil
            let size = home ? 42.0 : hasLadder ? 25 : 33, x = home ? 21.0 : hasLadder ? 24 : 16, y = home ? 15.0 : hasLadder ? 4 : 9
            c.moved(p.x - x, p.y - y, scale: size / icon.width).fill(icon.path, home || dark ? 0xFFF6E4 : rowInks[row], home ? 1 : 0.92)
        }
        c.text("\(n)", p.x - 27, p.y - 15, 14, home ? 0xFBF3E2 : ink, home ? 1 : 0.75)
    }

    // folded up in its square, then it swings round to face where it goes and slides out
    private func drawLadder(_ ctx: GraphicsContext, _ n: Int) {
        let q = ladder[n]!, a = at(n), b = at(ladders[n]!), length = hypot(b.x - a.x, b.y - a.y)
        let swing = smooth(clamp(q / 0.55)), s = pow(clamp((q - 0.2) / 0.8), 1.4) - 1
        let slide = 1 + 1.7 * s * s * s + 0.7 * s * s // goes a tiny bit too far, then settles
        let angle = mix(atan2(-39, 4), atan2(b.y - a.y, b.x - a.x), swing), ux = cos(angle), uy = sin(angle)
        let x = a.x + 13 * (1 - swing), y = a.y + 25 * (1 - swing), grown = mix(39, length, slide)
        let half = mix(8, 10, swing), px = -uy * half, py = ux * half
        let count = Int((length / 17).rounded()), gap = mix(13, length / Double(count), swing)
        var rails = Path(), rungs = Path()
        for i in 1..<count {
            let d = Double(i) * gap, w = easeOut(clamp((grown - d) / 13)), wonk = (rnd(Double(n + i)) - 0.5) * 3 * w
            if w < 0.05 { break }
            rungs.line(x + ux * d + px * w, y + uy * d + py * w + wonk, x + ux * d - px * w, y + uy * d - py * w - wonk)
        }
        rails.line(x + px, y + py, x + ux * grown + px, y + uy * grown + py)
        rails.line(x - px, y - py, x + ux * grown - px, y + uy * grown - py)
        var both = rails
        both.addPath(rungs)
        ctx.moved(2, 3).stroke(both, ink, 5, 0.2)
        ctx.stroke(rungs, 0xFFF3D6, 4)
        ctx.stroke(rails, 0x6B4128, 5)
    }

    private func drawSnake(_ ctx: GraphicsContext, _ n: Int, _ time: Double) {
        let s = snake[n]!, t = s.awake, (skin, stripe) = skins[heads.firstIndex(of: n)! % 5]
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
        // the two sides of the body
        var left: [CGPoint] = [], right: [CGPoint] = []
        for k in p.indices {
            let a = p[max(0, k - 1)], b = p[min(p.count - 1, k + 1)], l = max(hypot(b.x - a.x, b.y - a.y), 0.001)
            let nx = -(b.y - a.y) / l * p[k].z, ny = (b.x - a.x) / l * p[k].z
            left.append(CGPoint(x: p[k].x + nx, y: p[k].y + ny))
            right.append(CGPoint(x: p[k].x - nx, y: p[k].y - ny))
        }
        let body = Path(rounded: left + right.reversed())
        var stripes = Path()
        for k in stride(from: 5, to: p.count - 3, by: 6) {
            stripes.addPath(Path(polygon: [left[k], left[k + 1], left[k + 2], right[k + 2], right[k + 1], right[k]]))
        }

        let peek = s.peek, open = t > 0.5 || peek > 0.4
        let hx = p[0].x, hy = p[0].y - peek * 5 * (1 - t)
        let angle = atan2(hy - p[3].y, hx - p[3].x) * 180 / .pi + peek * (1 - t) * 16 * sin(time * 2.6 + Double(n))
        let size = (mix(0.8, 1.12, t) + peek * 0.12) * (1 + abs(s.chomp) * 0.12)

        var c = ctx
        if !open { // breathing
            let box = body.boundingRect.union(body.boundingRect.offsetBy(dx: 2, dy: 3)), b = 1 + 0.05 * wave(time + Double(n) * 0.37, 2.8)
            c = ctx.scaled(b, b, around: box.midX, box.minY + box.height * 0.8)
        }
        c.moved(2, 3).fill(body, ink, 0.2)
        c.fill(body, skin)
        c.stroke(body, skin, 1.5)
        c.fill(stripes, stripe)

        let head = c.moved(hx, hy, rotate: angle, scale: size)
        if open {
            let tongue = peek > 0.4 && t < 0.5 ? 2 + 7 * pow(abs(sin(time * 9 + Double(n))), 3) : 8
            var fork = Path()
            fork.line(15, 0, 15 + tongue, 0)
            fork.line(15 + tongue, 0, 19 + tongue, -4)
            fork.line(15 + tongue, 0, 19 + tongue, 4)
            head.stroke(fork, 0xC8402E, 2.2)
        }
        head.fill("M-9 -9C0 -14 16 -11 17 0C16 11 0 14 -9 9Z", skin)
        for side in [1.0, -1.0] {
            if open {
                head.dot(4, side * 6, 4.2, 0xFFF8EA)
                head.dot(5.4, side * 6, 2.1, ink)
            } else {
                var lid = Path()
                lid.move(to: CGPoint(x: 1.5, y: side * 6))
                lid.addQuadCurve(to: CGPoint(x: 7.5, y: side * 6), control: CGPoint(x: 4.5, y: side * 9.4))
                head.stroke(lid, 0xFFF8EA, 1.8)
            }
        }
        if open || time == 0 { return }
        for (size, delay) in [(12.0, 0.0), (9.0, 1.2)] { // zzz
            let q = ((time + Double(n) * 0.5 + delay) / 2.4).truncatingRemainder(dividingBy: 1)
            ctx.text("z", at(n).x + 15 + 7 * q, at(n).y - 14 + 4 - 17 * q, size, ink, q < 0.25 ? q * 3 : 1 - q)
        }
    }

    private func drawMat(_ ctx: GraphicsContext) {
        ctx.moved(3, 4).fill(matPaper, ink, 0.18)
        ctx.fill(matPaper, 0x394A70)
        ctx.stroke(Path(roundedRect: mat.insetBy(dx: 9, dy: 9), cornerRadius: 9, style: .circular), with: .color(Color(0xF0C56B)),
                   style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [8, 7]))
    }

    private func drawCowrie(_ ctx: GraphicsContext, _ c: Cowrie) {
        ctx.moved(c.x + c.lift * 0.15 + 2, c.y + c.lift * 0.3 + 4, rotate: c.turn, scale: 0.84 * max(0.12, abs(c.flip)), 0.84)
            .fill(Shell.outline, 0x131A2B, 0.35 - c.lift * 0.002)
        let s = ctx.moved(c.x, c.y - c.lift, rotate: c.turn, scale: 0.84 * c.size * max(0.06, abs(c.flip)), 0.84 * c.size)
        if c.lit {
            s.fill(Shell.outline, 0xF08A2C)
            s.stroke(svg(Shell.outline), 0xF08A2C, 9)
        }
        if c.up {
            s.fill(Shell.outline, 0xFFF3DC)
            s.fill(Shell.shade, 0xF3D3B0)
            s.fill(Shell.mouth, 0x7C3325)
            s.stroke(Shell.teeth, 0xFFF3DC, 2.3)
        } else {
            s.fill(Shell.outline, 0xE2A35C)
            s.fill(Shell.back, 0xB96A35)
            for (x, y, r) in Shell.spots { s.dot(x, y, r, 0xF6CF8F) }
            s.stroke(svg(Shell.shine), 0xFFE9C4, 3)
        }
    }

    private func drawPuff(_ ctx: GraphicsContext, _ p: Puff) {
        let e = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.3, y: 1)).value(at: p.t)
        ctx.dot(p.x + cos(p.angle) * 24 * e, p.y + (sin(p.angle) * 8 - 4) * e, p.r * mix(1, 0.3, e), p.color, 0.9 * (1 - e))
    }

    private func drawPin(_ ctx: GraphicsContext, _ time: Double) {
        let c = ctx.moved(pin.x, pin.y + 2)
        c.fill(Path(ellipseIn: CGRect(x: -17, y: 17, width: 38, height: 10)), ink, 0.28)
        let body = c.moved(0, 22 - pin.lift, rotate: pin.turn, scale: pin.sx, pin.sy).moved(0, -22).moved(0, 3.3, scale: 0.85)
        drawLotus(body, mood, time, open: mood == .happy && pos == moksha)
    }

    private func drawTip(_ ctx: GraphicsContext, _ n: Int) {
        let p = at(n), text = "\(n) · \(name(n))", w = textWidth(text, 15) + 24, below = p.y - tileSize / 2 - 34 < 4
        let top = below ? p.y + tileSize / 2 + 7 : p.y - tileSize / 2 - 34, x = min(max(p.x, w / 2 + 4), 796 - w / 2)
        ctx.fill(Path(roundedRect: CGRect(x: x - w / 2, y: top, width: w, height: 28), cornerRadius: 10, style: .circular), ink)
        let y = below ? top : top + 28, tip = below ? top - 7 : top + 35
        ctx.fill(Path(polygon: [CGPoint(x: p.x - 6, y: y), CGPoint(x: p.x + 6, y: y), CGPoint(x: p.x, y: tip)]), ink)
        ctx.text(text, x, top + 19, 15, cream, centered: true)
    }

    private func drawBubble(_ page: GraphicsContext, _ b: Bubble) {
        let w = textWidth(b.text, 18) + 34, h = 38.0, x = b.at.x, below = b.at.y < 90
        let middle = max(w / 2 + 8, min(x, 632 - w / 2)), top = below ? b.at.y + 38 : b.at.y - 84, tip = below ? top - 13 : top + h + 13
        let edge = [(0, 4), (w * 0.3, 0), (w * 0.7, 2), (w, 5), (w + 2, h * 0.5), (w - 1, h - 4), (w * 0.6, h), (w * 0.25, h - 2), (1, h - 3), (-2, h * 0.5)]
        let shape = Path(polygon: edge.map { CGPoint(x: $0.0 + middle - w / 2, y: $0.1 + top) })
        page.faded(b.opacity).drawLayer { layer in // fades as one piece
            let ctx = layer.scaled(b.size, b.size, around: x, tip), y = below ? top : top + h
            ctx.fill(shape, ink)
            ctx.stroke(shape, ink, 10)
            ctx.fill(Path(polygon: [CGPoint(x: x - 8, y: y), CGPoint(x: x + 8, y: y), CGPoint(x: x, y: tip)]), ink)
            ctx.text(b.text, middle, top + 25, 18, cream, centered: true)
        }
    }
}

// goes 0 to 1 and back, slow at the ends
func wave(_ time: Double, _ length: Double) -> Double { (1 - cos(2 * .pi * time / length)) / 2 }

@MainActor func drawLotus(_ ctx: GraphicsContext, _ mood: Mood, _ time: Double, open: Bool) {
    func sticker(_ c: GraphicsContext, _ d: String) { // cream outline, like a cut out
        c.fill(d, 0xFFF8EA)
        c.stroke(svg(d), 0xFFF8EA, 7)
    }
    sticker(ctx, Lotus.leafL)
    sticker(ctx, Lotus.leafR)
    ctx.fill(Lotus.leafL, 0x5E8F4F)
    ctx.fill(Lotus.leafR, 0x6FA25C)
    if open {
        let petals = [-80.0, -48, -16, 16, 48, 80].map { ctx.moved(0, 6, rotate: $0).moved(0, -6) }
        for p in petals { sticker(p, Lotus.petal) }
        for (i, p) in petals.enumerated() { p.fill(Lotus.petal, i % 2 == 1 ? 0xF7BFCC : 0xEC93AA) }
        return ctx.dot(0, 2, 12, 0xFFD467)
    }
    var c = ctx
    if mood == .scared { // shaking
        let q = (time / 0.14).truncatingRemainder(dividingBy: 1)
        c = ctx.moved(q < 0.25 ? -q * 4 : q < 0.75 ? q * 4 - 2 : 4 - q * 4, 0)
    } else {
        let s = wave(time, 2.8) * 0.025
        c = ctx.scaled(1 + s, 1 - s, around: 0, 17)
    }
    for d in [Lotus.middle, Lotus.left, Lotus.right] { sticker(c, d) }
    c.fill(Lotus.middle, 0xF4A9BE)
    c.stroke(svg(Lotus.shine), 0xFCD3DE, 2.5)
    c.fill(Lotus.left, 0xE27C9B)
    c.fill(Lotus.right, 0xD96B8C)
}

extension Path {
    // a soft closed curve through the middle of each pair of points
    init(rounded a: [CGPoint]) {
        func middle(_ p: CGPoint, _ q: CGPoint) -> CGPoint { CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2) }
        self.init()
        move(to: middle(a[0], a[1]))
        for i in 1...a.count {
            let p = a[i % a.count]
            addQuadCurve(to: middle(p, a[(i + 1) % a.count]), control: p)
        }
        closeSubpath()
    }
}
