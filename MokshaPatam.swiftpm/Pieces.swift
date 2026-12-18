import RealityKit
import SwiftUI

// sheets
@MainActor func paperSheets() -> Entity {
    let box = CGRect(x: -page.width / 2, y: -page.height / 2, width: page.width, height: page.height)

    func sheet(_ bigger: Double, seed: Double) -> Path {
        Path(torn: box.insetBy(dx: -bigger, dy: -bigger), steps: 14, wonk: 7, seed: seed)
    }

    func window(_ hole: CGRect, seed: Double) -> Path {
        Path(torn: hole.offsetBy(dx: box.minX, dy: box.minY), steps: 16, wonk: 5, seed: seed)
    }

    let frame = sheet(2, seed: 700)
        .subtracting(window(boardBox.insetBy(dx: -5, dy: -5), seed: 60))
        .subtracting(window(matBox.insetBy(dx: -7, dy: -7), seed: 30))

    return Entity([
        cut(sheet(14, seed: 3), 0xC9B994),
        cut(sheet(8, seed: 400), 0xE6DDC9).up(gap),
        cut(frame, paper).up(squareHeight + gap),
    ])
}

@MainActor func paperTile(_ square: Int, _ print: Print) -> Entity {
    let middle = at(square)
    let tile = cut(tilePapers[square - 1], tileColor(square), print: print)
    return Entity([tile.at(SIMD3(Float(-middle.x), 0, Float(-middle.y)))])
}

@MainActor func paperMat() -> Entity {
    let area = matBox.insetBy(dx: -8, dy: -8).offsetBy(dx: -matX, dy: -matY)
    let stitches = Print(area, on: 0x394A70, scale: 5) { ctx in
        drawStitches(ctx.moved(-matX, -matY))
    }
    return cut(matPaper.moved(-matX, -matY), 0x394A70, print: stitches).at(spot(matX, matY, squareHeight))
}

// ladder
@MainActor final class PaperLadder {
    let root = Entity()
    private let foot: Int
    private let rails = Entity()
    private var rungs: [Entity] = []
    private var shown = -1.0

    init(_ foot: Int) {
        self.foot = foot
        var rung = Path()
        rung.line(0, -10, 0, 10)
        let length = distance(at(foot), at(ladders[foot]!))
        for _ in 1..<Int((length / 17).rounded()) {
            rungs.append(cut(rung.outlined(4), 0xFFF3D6))
        }
        for piece in rungs + [rails] { root.addChild(piece) }
    }

    func update(_ game: Game) {
        let unfolded = game.ladder[foot]!
        if unfolded == shown { return }
        shown = unfolded

        let pose = game.ladderPose(foot)
        let lift = sin(pose.swing * .pi)
        root.position = spot(pose.x, pose.y, boardTop + 2 + 24 * lift)
        root.orientation = turn(-pose.angle * 180 / .pi, upward) * turn(12 * lift, toYou)

        var sides = Path()
        sides.line(0, pose.half, pose.length, pose.half)
        sides.line(0, -pose.half, pose.length, -pose.half)
        rails.children.removeAll()
        rails.addChild(cut(sides.outlined(5), 0x6B4128).up(1.5))

        for (i, paper) in rungs.enumerated() {
            paper.isEnabled = i < pose.rungs.count
            if !paper.isEnabled { continue }
            let rung = pose.rungs[i]
            paper.position = SIMD3(Float(rung.along), 0, 0)
            paper.scale.z = Float(pose.half * rung.width / 10)
            paper.orientation = turn(rung.tilt * 5, upward)
        }
    }
}

// snake
@MainActor final class PaperSnake {
    let root = Entity()
    private let head: Int
    private let body = ModelEntity()
    private let face = Entity()
    private let awakeFace: Entity
    private let sleepingFace: Entity
    private let tongue: Entity
    private let snores: [Entity]
    private let materials: [PhysicallyBasedMaterial]
    private let layer: Double
    private var shown: [Double] = []
    private var height = 0.0

    init(_ head: Int) {
        self.head = head
        layer = Double(heads.firstIndex(of: head)!) * 0.7
        let (skin, stripe) = colors(ofSnake: head)
        materials = [paperColor(skin), paperColor(stripe)]

        var fork = Path()
        fork.line(-8, 0, 0, 0)
        fork.line(0, 0, 4, -4)
        fork.line(0, 0, 4, 4)
        tongue = cut(fork.outlined(2.2), 0xC8402E)

        func makeFace(open: Bool) -> Entity {
            let area = CGRect(x: -20, y: -20, width: 40, height: 40)
            return cut(svg(snakeHead), skin, print: Print(area, on: skin) { drawHead($0, skin, open: open) })
        }
        awakeFace = Entity([makeFace(open: true), tongue])
        sleepingFace = makeFace(open: false)
        snores = [12.0, 9].map { cut(Path(letter: "z", size: $0), 0x6B5A4C, standing: true) }

        face.addChild(sleepingFace)
        face.addChild(awakeFace)
        for piece in [body, face] + snores { root.addChild(piece) }
    }

    func update(_ game: Game, _ time: Double, facing: simd_quatf) {
        let snake = game.snake[head]!
        let pose = game.snakePose(head, time)
        let home = at(head)

        let wanted = game.eating == head ? 17 : 1.5 + clamp(snake.awake) * (4 + layer)
        height += (wanted - height) * 0.2
        root.position = spot(home, boardTop + height + snake.peek * 2)

        let now = [snake.awake, snake.lunge, snake.bulge]
        if now != shown {
            shown = now
            fold(pose.spine)
        }

        let breath = pose.open ? 1 : Float(1 + 0.05 * wave(time + Double(head) * 0.37, 2.8))
        body.scale = SIMD3(breath, 1, breath)
        face.position = SIMD3(Float(pose.x - home.x) * breath, 0.2, Float(pose.y - home.y) * breath)
        face.orientation = turn(-pose.angle, upward)
        face.scale = SIMD3(Float(pose.size), 1, Float(pose.size))
        awakeFace.isEnabled = pose.open
        sleepingFace.isEnabled = !pose.open
        tongue.position = SIMD3(Float(15 + pose.tongue), -0.2, 0)

        for (i, letter) in snores.enumerated() {
            let t = snore(head, time, delay: Double(i) * 1.2)
            let opacity = t < 0.25 ? t * 3 : 1 - t
            letter.fade(to: pose.open || time == 0 ? 0 : opacity)
            letter.position = SIMD3(Float(15 + 7 * t), Float(10 + 24 * t), -8)
            letter.orientation = facing
        }
    }

    private func fold(_ spine: [SpinePoint]) {
        let home = at(head)
        func flat(_ point: CGPoint) -> SIMD3<Float> {
            SIMD3(Float(point.x - home.x), 0, Float(point.y - home.y))
        }
        let (left, right) = sides(of: spine)
        let ribbon = Ribbon(left.map(flat), right.map(flat))
        if let mesh = ribbon.mesh { body.model = ModelComponent(mesh: mesh, materials: materials) }
    }
}

private struct Ribbon {
    private var positions: [SIMD3<Float>] = []
    private var normals: [SIMD3<Float>] = []
    private var triangles: [UInt32] = []
    private var colors: [UInt32] = []

    init(_ left: [SIMD3<Float>], _ right: [SIMD3<Float>]) {
        let thick = upward * Float(sheet)
        for i in 0..<left.count - 1 {
            let (a, b, c, d) = (left[i], left[i + 1], right[i + 1], right[i])
            let out = direction(from: d, to: a)
            let striped = i >= 5 && i < left.count - 3 && (i - 5) % 6 < 2
            addFace(a + thick, b + thick, c + thick, d + thick, upward, color: striped ? 1 : 0)
            addFace(a, b, b + thick, a + thick, out)
            addFace(d, c, c + thick, d + thick, -out)
        }
        let a = left.last!
        let d = right.last!
        addFace(a, d, d + thick, a + thick, cross(direction(from: d, to: a), upward))
    }

    private func direction(from d: SIMD3<Float>, to a: SIMD3<Float>) -> SIMD3<Float> {
        normalize(a - d + SIMD3(0, 0, 0.0001))
    }

    private mutating func addFace(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, _ normal: SIMD3<Float>, color: UInt32 = 0) {
        let i = UInt32(positions.count)
        positions += [a, b, c, d]
        normals += [normal, normal, normal, normal]
        triangles += [i, i + 1, i + 2, i, i + 2, i + 3]
        colors += [color, color]
    }

    @MainActor var mesh: MeshResource? {
        var descriptor = MeshDescriptor()
        descriptor.positions = .init(positions)
        descriptor.normals = .init(normals)
        descriptor.primitives = .triangles(triangles)
        descriptor.materials = .perFace(colors)
        return try? .generate(from: [descriptor])
    }
}

// lotus
@MainActor final class PaperLotus {
    let root = Entity()
    private let card = Entity()
    private let bud: Entity
    private let flower: Entity
    private var bloom = 0.0
    private var height = 5.0

    init() {
        func side(_ shapes: [Path], open: Bool) -> Entity {
            let area = CGRect(x: -48, y: -52, width: 96, height: 96)
            let outline = shapes.reduce(Path()) { $0.union($1) }
            let print = Print(area, on: 0xFFF8EA) { drawLotus($0, .ok, 0, open: open) }
            return cut(outline.fatter(7), 0xFFF8EA, print: print)
        }
        let leaves = [svg(Lotus.leafL), svg(Lotus.leafR)]
        let closed = [svg(Lotus.middle), svg(Lotus.left), svg(Lotus.right)]
        let petals = Lotus.angles.map { angle in
            svg(Lotus.petal)
                .moved(0, -6)
                .applying(CGAffineTransform(rotationAngle: angle * .pi / 180))
                .moved(0, 6)
        }
        bud = side(leaves + closed, open: false)
        flower = side(leaves + petals, open: true)
        flower.orientation = turn(180, toYou)
        card.addChild(bud)
        card.addChild(flower)
        root.addChild(card)
    }

    func update(_ game: Game, _ time: Double) {
        let pin = game.pin
        let scared = game.mood == .scared
        let blooming = game.mood == .happy && game.pos == moksha
        let snakeAwake = game.snake.values.contains { $0.awake > 0.05 }
        height += ((snakeAwake ? 14 : 5) - height) * 0.15
        bloom += ((blooming ? 1 : 0) - bloom) * 0.07

        let size = 0.85
        let breath = scared ? 0 : (wave(time, 2.8) - 0.5) * 0.04
        let shiver = scared ? sin(time * 45) * 1.5 : 0
        let wide = pin.wide * (1 + breath)
        let tall = pin.tall * (1 - breath)

        root.position = spot(pin.x + shiver, pin.y + 24 - 18.7 * tall, boardTop + height + pin.lift + 26 * sin(bloom * .pi))
        root.orientation = turn(-pin.turn, upward)
        root.scale = SIMD3(Float(wide * size), Float(size), Float(tall * size))
        root.fade(to: game.pinOpacity)
        card.orientation = turn(bloom * 180, toYou)
        bud.isEnabled = bloom < 0.5
        flower.isEnabled = !bud.isEnabled
    }
}

// cowrie
@MainActor final class PaperShell {
    let root = Entity()
    private let shell: Entity
    private let glowing: Entity

    init() {
        func face(up: Bool, on color: Hex) -> Print {
            Print(CGRect(x: -40, y: -40, width: 80, height: 80), on: color) { drawShell($0, up: up) }
        }
        let outline = svg(Shell.outline)
        shell = cut(outline, 0xFFF3DC, print: face(up: true, on: 0xFFF3DC), back: face(up: false, on: 0xE2A35C)).up(-sheet / 2)
        glowing = cut(outline.fatter(9), 0xF08A2C, print: face(up: true, on: 0xF08A2C)).up(-sheet / 2)
        let both = Entity([shell, glowing])
        both.scale = SIMD3(0.84, 1, 0.84)
        root.addChild(both)
    }

    func update(_ cowrie: Cowrie) {
        root.transform = PaperShell.lying(cowrie)
        shell.isEnabled = !cowrie.lit
        glowing.isEnabled = cowrie.lit
    }

    static func lying(_ cowrie: Cowrie) -> Transform {
        Transform(
            scale: SIMD3(repeating: Float(cowrie.size)),
            rotation: turn(-cowrie.turn, upward) * turn(cowrie.up ? 0 : 180, toYou),
            translation: spot(cowrie.x, cowrie.y, boardTop + 4.5)
        )
    }
}

// bubble
@MainActor final class PaperBubble {
    let root = Entity()
    private var text = ""

    func show(_ text: String, _ position: SIMD3<Float>, size: Double, opacity: Double, facing: simd_quatf) {
        if text != self.text {
            self.text = text
            root.children.removeAll()
            root.addChild(card(text))
        }
        root.position = position
        root.orientation = facing
        root.scale = SIMD3(repeating: Float(size))
        root.fade(to: opacity)
    }

    private func card(_ text: String) -> Entity {
        let half = textWidth(text, 24) / 2 + 20
        let corners: [(Double, Double)] = [
            (-half, -50), (-half * 0.4, -54), (half * 0.4, -52), (half, -49), (half + 2, -30), (half - 1, -14),
            (10, -11), (0, 2), (-10, -11), (-half + 1, -13), (-half - 2, -30),
        ]
        let shape = Path(polygon: corners.map { CGPoint(x: $0.0, y: $0.1) })
        let area = CGRect(x: -half - 8, y: -62, width: half * 2 + 16, height: 72)
        let print = Print(area, on: ink, scale: 6) { $0.text(text, 0, -24, 24, cream, centered: true) }
        return cut(shape.fatter(6), ink, standing: true, print: print)
    }
}
