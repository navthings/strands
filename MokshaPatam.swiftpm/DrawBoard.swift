import SwiftUI

let matPaper = Path(torn: matBox, steps: 9, wonk: 5) { side, step in
    Double(side * 9 + step)
} _: { side, step in
    Double(side * 13 + step + 50)
}

let tilePapers = (1...72).map { square in
    let size = tileSize - 5
    let box = CGRect(x: at(square).x - size / 2, y: at(square).y - size / 2, width: size, height: size)
    return Path(torn: box, steps: 5, wonk: 4.4) { side, step in
        Double(square * 31 + side * 7 + step)
    } _: { side, step in
        Double(square * 17 + side * 5 + step + 90)
    }
}

extension Game {
    func draw(_ page: GraphicsContext, _ time: Double) {
        let board = page.moved(shake.x, shake.y)
        drawTiles(board)
        for foot in feet {
            drawLadder(board.faded(ladderOpacity), foot)
        }

        let sleepiest = heads.sorted { (snake[$0]!.awake, $0) < (snake[$1]!.awake, $1) }
        for head in sleepiest where head != eating {
            drawSnake(board.faded(snakeOpacity), head, time)
        }

        let mat = board.scaled(matSize, matSize, around: matX, matY)
        drawMat(mat.faded(matOpacity))
        for cowrie in cowries {
            drawCowrie(mat.faded(cowrieOpacity), cowrie)
        }

        for puff in puffs.values { drawPuff(board, puff) }
        drawPin(board.faded(pinOpacity), time)
        if eating > 0 { drawSnake(board, eating, time) }
        if let tip, tipOpacity > 0 { drawTip(board.faded(tipOpacity), tip) }
        if let bubble { drawBubble(board, bubble) }
    }

    // tiles
    func takePicture(_ scale: Double) {
        tilesPicture = printSquares(scale).map { Image(uiImage: $0) }
    }

    func printSquares(_ scale: Double) -> UIImage? {
        let canvas = Canvas { [self] ctx, _ in
            for square in 1...72 { drawTile(ctx, square) }
        }
        let renderer = ImageRenderer(content: canvas.frame(width: page.width, height: page.height))
        renderer.scale = scale
        return renderer.uiImage
    }

    private func drawTiles(_ ctx: GraphicsContext) {
        guard let tilesPicture else { return }
        let everything = CGRect(origin: .zero, size: page)
        let moving = (1...72).filter { tiles[$0 - 1] != Tile() }

        if moving.count < 72 {
            var still = ctx
            if !moving.isEmpty {
                var holes = Path()
                for square in moving { holes.addRect(box(square)) }
                still.clip(to: holes, options: .inverse)
            }
            still.draw(tilesPicture, in: everything)
        }
        for square in moving {
            let tile = tiles[square - 1]
            if tile.opacity <= 0 { continue }
            var copy = ctx.faded(tile.opacity).scaled(tile.wide, tile.tall, around: at(square).x, at(square).y, drop: tile.drop)
            copy.clip(to: Path(box(square)))
            copy.draw(tilesPicture, in: everything)
        }
    }

    private func box(_ square: Int) -> CGRect {
        CGRect(x: at(square).x - tileSize / 2, y: at(square).y - tileSize / 2, width: tileSize, height: tileSize)
    }

    private func drawTile(_ ctx: GraphicsContext, _ square: Int) {
        let tile = ctx.moved(at(square).x, at(square).y)
        ctx.fill(tilePapers[square - 1], tileColor(square))

        if let icon = icons[square] {
            let color = isDark(square) ? 0xFFF6E4 : rowInks[(square - 1) / 9]
            if square == moksha {
                tile.moved(-21, -15, scale: 42 / icon.width).fill(icon.path, 0xFFF6E4)
            } else if ladders[square] != nil {
                tile.moved(-24, -4, scale: 25 / icon.width).fill(icon.path, color, 0.92)
            } else {
                tile.moved(-16, -9, scale: 33 / icon.width).fill(icon.path, color, 0.92)
            }
        }
        if square == moksha {
            tile.text("\(square)", -27, -15, 14, 0xFBF3E2)
        } else {
            tile.text("\(square)", -27, -15, 14, ink, 0.75)
        }
    }

    // ladders
    private func drawLadder(_ ctx: GraphicsContext, _ foot: Int) {
        let pose = ladderPose(foot)
        let ladder = ctx.moved(pose.x, pose.y, rotate: pose.angle * 180 / .pi)
        let shadow = ctx.moved(2, 3).moved(pose.x, pose.y, rotate: pose.angle * 180 / .pi)

        var rails = Path()
        rails.line(0, pose.half, pose.length, pose.half)
        rails.line(0, -pose.half, pose.length, -pose.half)

        var rungs = Path()
        for rung in pose.rungs {
            let half = pose.half * rung.width
            let leanX = rung.tilt * sin(pose.angle)
            let leanY = rung.tilt * cos(pose.angle)
            rungs.line(rung.along + leanX, half + leanY, rung.along - leanX, -half - leanY)
        }

        var both = rails
        both.addPath(rungs)
        shadow.stroke(both, ink, 5, 0.2)
        ladder.stroke(rungs, 0xFFF3D6, 4)
        ladder.stroke(rails, 0x6B4128, 5)
    }

    // snakes
    private func drawSnake(_ ctx: GraphicsContext, _ head: Int, _ time: Double) {
        let pose = snakePose(head, time)
        let (skin, stripe) = colors(ofSnake: head)
        let (left, right) = sides(of: pose.spine)
        let body = Path(rounded: left + right.reversed())

        var stripes = Path()
        for i in stride(from: 5, to: left.count - 3, by: 6) {
            stripes.addPath(Path(polygon: left[i...i + 2] + right[i...i + 2].reversed()))
        }

        var snake = ctx
        if !pose.open {
            let box = body.boundingRect.union(body.boundingRect.offsetBy(dx: 2, dy: 3))
            let breath = 1 + 0.05 * wave(time + Double(head) * 0.37, 2.8)
            snake = ctx.scaled(breath, breath, around: box.midX, box.minY + box.height * 0.8)
        }
        snake.moved(2, 3).fill(body, ink, 0.2)
        snake.fill(body, skin)
        snake.stroke(body, skin, 1.5)
        snake.fill(stripes, stripe)

        let face = snake.moved(pose.x, pose.y, rotate: pose.angle, scale: pose.size)
        if pose.open { drawTongue(face, pose.tongue) }
        drawHead(face, skin, open: pose.open)
        if !pose.open, time != 0 { drawSnores(ctx, head, time) }
    }

    private func drawTongue(_ ctx: GraphicsContext, _ length: Double) {
        let tip = 15 + length
        var fork = Path()
        fork.line(15, 0, tip, 0)
        fork.line(tip, 0, tip + 4, -4)
        fork.line(tip, 0, tip + 4, 4)
        ctx.stroke(fork, 0xC8402E, 2.2)
    }

    private func drawSnores(_ ctx: GraphicsContext, _ head: Int, _ time: Double) {
        for (size, delay) in [(12.0, 0.0), (9.0, 1.2)] {
            let t = snore(head, time, delay: delay)
            ctx.text("z", at(head).x + 15 + 7 * t, at(head).y - 10 - 17 * t, size, ink, t < 0.25 ? t * 3 : 1 - t)
        }
    }

    // mat
    private func drawMat(_ ctx: GraphicsContext) {
        ctx.moved(3, 4).fill(matPaper, ink, 0.18)
        ctx.fill(matPaper, 0x394A70)
        drawStitches(ctx)
    }

    private func drawCowrie(_ ctx: GraphicsContext, _ cowrie: Cowrie) {
        let flat = abs(cowrie.flip)
        ctx.moved(cowrie.x + cowrie.lift * 0.15 + 2, cowrie.y + cowrie.lift * 0.3 + 4, rotate: cowrie.turn, scale: 0.84 * max(0.12, flat), 0.84)
            .fill(Shell.outline, 0x131A2B, 0.35 - cowrie.lift * 0.002)

        let size = 0.84 * cowrie.size
        let shell = ctx.moved(cowrie.x, cowrie.y - cowrie.lift, rotate: cowrie.turn, scale: size * max(0.06, flat), size)
        if cowrie.lit {
            shell.fill(Shell.outline, 0xF08A2C)
            shell.stroke(Shell.outline, 0xF08A2C, 9)
        }
        drawShell(shell, up: cowrie.up)
    }

    // lotus
    private func drawPin(_ ctx: GraphicsContext, _ time: Double) {
        let spot = ctx.moved(pin.x, pin.y + 2)
        spot.fill(Path(ellipseIn: CGRect(x: -17, y: 17, width: 38, height: 10)), ink, 0.28)
        let lotus = spot
            .moved(0, 22 - pin.lift, rotate: pin.turn, scale: pin.wide, pin.tall)
            .moved(0, -18.7, scale: 0.85)
        drawLotus(lotus, mood, time, open: mood == .happy && pos == moksha)
    }

    private func drawPuff(_ ctx: GraphicsContext, _ puff: Puff) {
        let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.3, y: 1))
        let t = curve.value(at: puff.t)
        let x = puff.x + cos(puff.angle) * 24 * t
        let y = puff.y + (sin(puff.angle) * 8 - 4) * t
        ctx.dot(x, y, puff.r * mix(1, 0.3, t), puff.color, 0.9 * (1 - t))
    }

    // talking
    private func drawTip(_ ctx: GraphicsContext, _ square: Int) {
        let spot = at(square)
        let text = "\(square) · \(name(square))"
        let width = textWidth(text, 15) + 24
        let x = min(max(spot.x, width / 2 + 4), page.width - 4 - width / 2)
        let above = spot.y - tileSize / 2 - 34
        let below = above < 4
        let top = below ? spot.y + tileSize / 2 + 7 : above

        ctx.fill(Path(box: CGRect(x: x - width / 2, y: top, width: width, height: 28), corner: 10), ink)
        drawArrow(ctx, x: spot.x, half: 6, from: below ? top : top + 28, to: below ? top - 7 : top + 35)
        ctx.text(text, x, top + 19, 15, cream, centered: true)
    }

    private func drawBubble(_ ctx: GraphicsContext, _ bubble: Bubble) {
        let spot = bubble.at
        let width = textWidth(bubble.text, 18) + 34
        let height = 38.0
        let middle = max(width / 2 + 8, min(spot.x, 632 - width / 2))
        let below = spot.y < 90
        let top = below ? spot.y + 38 : spot.y - 84
        let edge = below ? top : top + height
        let tip = below ? top - 13 : top + height + 13

        let corners: [(Double, Double)] = [
            (0, 4), (width * 0.3, 0), (width * 0.7, 2), (width, 5), (width + 2, height * 0.5),
            (width - 1, height - 4), (width * 0.6, height), (width * 0.25, height - 2), (1, height - 3), (-2, height * 0.5),
        ]
        let shape = Path(polygon: corners.map { CGPoint(x: $0.0, y: $0.1) }).moved(middle - width / 2, top)

        ctx.faded(bubble.opacity).drawLayer { layer in
            let card = layer.scaled(bubble.size, bubble.size, around: spot.x, tip)
            card.fill(shape, ink)
            card.stroke(shape, ink, 10)
            drawArrow(card, x: spot.x, half: 8, from: edge, to: tip)
            card.text(bubble.text, middle, top + 25, 18, cream, centered: true)
        }
    }

    private func drawArrow(_ ctx: GraphicsContext, x: Double, half: Double, from edge: Double, to tip: Double) {
        let corners = [CGPoint(x: x - half, y: edge), CGPoint(x: x + half, y: edge), CGPoint(x: x, y: tip)]
        ctx.fill(Path(polygon: corners), ink)
    }
}

func snore(_ head: Int, _ time: Double, delay: Double) -> Double {
    ((time + Double(head) * 0.5 + delay) / 2.4).truncatingRemainder(dividingBy: 1)
}

@MainActor func drawStitches(_ ctx: GraphicsContext) {
    let style = StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [8, 7])
    ctx.stroke(Path(box: matBox.insetBy(dx: 9, dy: 9), corner: 9), with: .color(Color(0xF0C56B)), style: style)
}

@MainActor func drawHead(_ ctx: GraphicsContext, _ skin: Hex, open: Bool) {
    ctx.fill(snakeHead, skin)
    for side in [1.0, -1.0] {
        if open {
            ctx.dot(4, side * 6, 4.2, 0xFFF8EA)
            ctx.dot(5.4, side * 6, 2.1, ink)
        } else {
            var lid = Path()
            lid.move(to: CGPoint(x: 1.5, y: side * 6))
            lid.addQuadCurve(to: CGPoint(x: 7.5, y: side * 6), control: CGPoint(x: 4.5, y: side * 9.4))
            ctx.stroke(lid, 0xFFF8EA, 1.8)
        }
    }
}

@MainActor func drawShell(_ ctx: GraphicsContext, up: Bool) {
    if up {
        ctx.fill(Shell.outline, 0xFFF3DC)
        ctx.fill(Shell.shade, 0xF3D3B0)
        ctx.fill(Shell.mouth, 0x7C3325)
        ctx.stroke(Shell.teeth, 0xFFF3DC, 2.3)
    } else {
        ctx.fill(Shell.outline, 0xE2A35C)
        ctx.fill(Shell.back, 0xB96A35)
        for (x, y, radius) in Shell.spots { ctx.dot(x, y, radius, 0xF6CF8F) }
        ctx.stroke(Shell.shine, 0xFFE9C4, 3)
    }
}

@MainActor func drawLotus(_ ctx: GraphicsContext, _ mood: Mood, _ time: Double, open: Bool) {
    drawSticker(ctx, Lotus.leafL)
    drawSticker(ctx, Lotus.leafR)
    ctx.fill(Lotus.leafL, 0x5E8F4F)
    ctx.fill(Lotus.leafR, 0x6FA25C)
    if open {
        drawFlower(ctx)
    } else if mood == .scared {
        let t = (time / 0.14).truncatingRemainder(dividingBy: 1)
        let shiver = t < 0.25 ? -t * 4 : t < 0.75 ? t * 4 - 2 : 4 - t * 4
        drawBud(ctx.moved(shiver, 0))
    } else {
        let breath = wave(time, 2.8) * 0.025
        drawBud(ctx.scaled(1 + breath, 1 - breath, around: 0, 17))
    }
}

@MainActor private func drawSticker(_ ctx: GraphicsContext, _ shape: String) {
    ctx.fill(shape, 0xFFF8EA)
    ctx.stroke(shape, 0xFFF8EA, 7)
}

@MainActor private func drawBud(_ ctx: GraphicsContext) {
    for petal in [Lotus.middle, Lotus.left, Lotus.right] { drawSticker(ctx, petal) }
    ctx.fill(Lotus.middle, 0xF4A9BE)
    ctx.stroke(Lotus.shine, 0xFCD3DE, 2.5)
    ctx.fill(Lotus.left, 0xE27C9B)
    ctx.fill(Lotus.right, 0xD96B8C)
}

@MainActor private func drawFlower(_ ctx: GraphicsContext) {
    let petals = Lotus.angles.map { ctx.moved(0, 6, rotate: $0).moved(0, -6) }
    for petal in petals { drawSticker(petal, Lotus.petal) }
    for (i, petal) in petals.enumerated() {
        petal.fill(Lotus.petal, i % 2 == 0 ? 0xEC93AA : 0xF7BFCC)
    }
    ctx.dot(0, 2, 12, 0xFFD467)
}
