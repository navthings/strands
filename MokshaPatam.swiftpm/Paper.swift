import RealityKit
import SwiftUI

// the paper pieces for the table. a shadow box: only flat cutouts of the same shapes as the
// flat board, held a little apart so each one drops a shadow on the one below.
// same 800 x 580 page, plus a height
func spot(_ x: Double, _ y: Double, _ height: Double = 0) -> SIMD3<Float> {
    SIMD3(Float(x - page.width / 2), Float(height), Float(y - page.height / 2))
}
func turn(_ degrees: Double, _ axis: SIMD3<Float>) -> simd_quatf { simd_quatf(angle: Float(degrees * .pi / 180), axis: axis) }
let across = SIMD3<Float>(1, 0, 0), upward = SIMD3<Float>(0, 1, 0), toYou = SIMD3<Float>(0, 0, 1)

// how thick a piece is, and how high the layers of the board sit
let sheet = 1.2, gap = 3.2
let squareHeight = 8.0, boardTop = squareHeight + sheet, matTop = squareHeight + sheet

@MainActor private var papers: [UInt32: PhysicallyBasedMaterial] = [:]
@MainActor func paperColor(_ hex: UInt32) -> PhysicallyBasedMaterial {
    if let m = papers[hex] { return m }
    var m = PhysicallyBasedMaterial()
    m.baseColor = .init(tint: UIColor(Color(hex)))
    m.roughness = 1.0
    m.specular = 0.1
    m.faceCulling = .none
    papers[hex] = m
    return m
}

extension Entity {
    convenience init(_ children: [Entity]) {
        self.init()
        children.forEach { addChild($0) }
    }
    @discardableResult func at(_ p: SIMD3<Float>) -> Self { position = p; return self }
    @discardableResult func up(_ height: Double) -> Self { at(SIMD3(0, Float(height), 0)) }
    @discardableResult func forward(_ z: Double) -> Self { at(SIMD3(0, 0, Float(z))) }
    // doesn't cast a shadow
    func flat() -> Self {
        components.set(DynamicLightShadowComponent(castsShadow: false))
        children.forEach { _ = $0.flat() }
        return self
    }
    var fade: Double {
        get { Double(components[OpacityComponent.self]?.opacity ?? 1) }
        set {
            isEnabled = newValue > 0.01
            if newValue < 1 { components.set(OpacityComponent(opacity: Float(newValue))) } else { components.remove(OpacityComponent.self) }
        }
    }
}

// a drawing to print on a piece
struct Print {
    let ink: PhysicallyBasedMaterial, area: CGRect
    @MainActor init(_ image: UIImage?, _ area: CGRect) {
        var m = paperColor(paper)
        if let image = image?.cgImage, let texture = try? TextureResource(image: image, options: .init(semantic: .color)) {
            m.baseColor = .init(tint: .white, texture: .init(texture))
        }
        (ink, self.area) = (m, area)
    }
    // a little drawing on its own bit of paper
    @MainActor init(_ area: CGRect, on color: UInt32, scale: Double = 8, _ draw: @escaping @MainActor (GraphicsContext) -> Void) {
        let drawing = ImageRenderer(content: Canvas { ctx, _ in draw(ctx.moved(-area.minX, -area.minY)) }.frame(width: area.width, height: area.height).background(Color(color)))
        drawing.scale = scale
        self.init(drawing.uiImage, area)
    }
}

// cut a shape out of paper. it lies flat, or stands up facing you
@MainActor func cut(_ shape: Path, _ color: UInt32, standing: Bool = false, print: Print? = nil, back: Print? = nil) -> Entity {
    let big = 20.0 // cut it 20 times bigger then shrink it, small shapes come out broken
    var o = MeshResource.ShapeExtrusionOptions()
    o.extrusionMethod = .linear(depth: Float((sheet - 0.44) * big))
    o.boundaryResolution = .uniformSegmentsPerSpan(segmentCount: 6)
    o.chamferRadius = Float(0.22 * big) // a slightly soft edge
    o.chamferResolution = .uniformSegmentsPerSpan(segmentCount: 2)
    o.materialAssignment = .init(front: 0, back: 2, extrusion: 1, frontChamfer: 1, backChamfer: 1)

    // it comes as lots of little meshes, which is slow to draw. glue them into a top, an edge and a back
    var spots = [[SIMD3<Float>]](repeating: [], count: 3), normals = spots, corners = [[UInt32]](repeating: [], count: 3), drawing = [[SIMD2<Float>]](repeating: [], count: 3)
    // one mesh per loose bit, it drops some of them otherwise
    for bit in shape.applying(CGAffineTransform(scaleX: big, y: -big)).cgPath.componentsSeparated() {
        guard let mesh = try? MeshResource(extruding: Path(bit), extrusionOptions: o) else { continue }
        let low = mesh.bounds.min.z
        for part in mesh.contents.models.flatMap(\.parts) {
            let i = part.materialIndex
            if i == 2, back == nil { continue } // nobody sees underneath
            let first = UInt32(spots[i].count), area = (i == 2 ? back : print)?.area ?? CGRect(x: 0, y: 0, width: 1, height: 1)
            corners[i] += part.triangleIndices?.elements.map { $0 + first } ?? []
            for (p, n) in zip(part.positions.elements, part.normals?.elements ?? []) {
                let q = SIMD3(p.x, p.y, p.z - low) / Float(big), m = i == 2 ? -n : n // it thinks the back faces forward
                spots[i].append(standing ? q : SIMD3(q.x, q.z, -q.y))
                normals[i].append(standing ? m : SIMD3(m.x, m.z, -m.y))
                drawing[i].append(SIMD2(Float((Double(q.x) - area.minX) / area.width), Float(1 - (-Double(q.y) - area.minY) / area.height)))
            }
        }
    }
    let pieces = (0..<3).filter { !spots[$0].isEmpty }.map { i in
        var d = MeshDescriptor()
        d.positions = .init(spots[i])
        d.normals = .init(normals[i])
        d.textureCoordinates = .init(drawing[i])
        d.primitives = .triangles(corners[i])
        d.materials = .allFaces(UInt32(i))
        return d
    }
    guard let mesh = try? MeshResource.generate(from: pieces) else { return Entity() }
    return ModelEntity(mesh: mesh, materials: [print?.ink ?? paperColor(color), paperColor(lighter(color))] + (back.map { [$0.ink] } ?? []))
}
private func lighter(_ hex: UInt32) -> UInt32 { // the cut edge
    func part(_ shift: UInt32) -> UInt32 { UInt32(mix(Double(hex >> shift & 255), 250, 0.2)) << shift }
    return part(16) | part(8) | part(0)
}

extension Path {
    // letters as shapes, so they can be cut out too
    init(_ text: String, size: Double, centered: Bool = false) {
        let font = CTFontCreateWithName("Jua-Regular" as CFString, size, nil)
        var chars = Array(text.utf16), glyphs = [CGGlyph](repeating: 0, count: chars.count), widths = [CGSize](repeating: .zero, count: chars.count)
        CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count)
        let width = CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &widths, chars.count)
        var x = centered ? -width / 2 : 0
        self.init()
        for (glyph, w) in zip(glyphs, widths) {
            if let letter = CTFontCreatePathForGlyph(font, glyph, nil) {
                addPath(Path(letter), transform: CGAffineTransform(translationX: x, y: 0).scaledBy(x: 1, y: -1))
            }
            x += w.width
        }
    }
    init(dot r: Double, x: Double = 0, y: Double = 0) { self.init(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    init(torn r: CGRect, steps: Int, wonk: Double, seed: Double) {
        self.init(torn: r, steps: steps, wonk: wonk, { seed + Double($0 * 31 + $1) }, { seed + Double($0 * 37 + $1 + 90) })
    }
    func moved(_ x: Double, _ y: Double, scale: Double = 1) -> Path { applying(CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: scale)) }
    func outlined(_ width: Double, dash: [CGFloat] = []) -> Path { strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)) }
    func fatter(_ width: Double) -> Path { union(outlined(width)) }
}

// the sheets under the squares, and a frame on top with two windows torn out of it
@MainActor func paperSheets() -> Entity {
    let all = CGRect(x: -400, y: -290, width: 800, height: 580)
    func window(_ r: CGRect, _ seed: Double) -> Path { Path(torn: r.offsetBy(dx: -400, dy: -290), steps: 16, wonk: 5, seed: seed) }
    let squares = CGRect(x: boardX, y: boardY, width: tileSize * 9, height: tileSize * 8).insetBy(dx: -5, dy: -5)
    return Entity([
        cut(Path(torn: all.insetBy(dx: -14, dy: -14), steps: 14, wonk: 7, seed: 3), 0xC9B994),
        cut(Path(torn: all.insetBy(dx: -8, dy: -8), steps: 14, wonk: 7, seed: 400), 0xE6DDC9).up(gap),
        cut(Path(torn: all.insetBy(dx: -2, dy: -2), steps: 14, wonk: 7, seed: 700).subtracting(window(squares, 60)).subtracting(window(mat.insetBy(dx: -7, dy: -7), 30)), paper).up(squareHeight + gap),
    ])
}

// a square with its picture and number printed on it, straight from the flat board
@MainActor func paperTile(_ n: Int, _ print: Print) -> Entity {
    let p = at(n), row = (n - 1) / 9, dark = (row + Int((p.x - boardX) / tileSize)) % 2 == 1
    return Entity([cut(tilePapers[n - 1], n == moksha ? orange : dark ? rowColors[row] : tint(rowColors[row]), print: print).at(SIMD3(Float(-p.x), 0, Float(-p.y)))])
}

@MainActor func paperMat() -> Entity {
    let around = mat.insetBy(dx: -8, dy: -8).offsetBy(dx: -matX, dy: -matY)
    return cut(matPaper.moved(-matX, -matY), 0x394A70, print: Print(around, on: 0x394A70, scale: 5) { drawStitches($0.moved(-matX, -matY)) }).at(spot(matX, matY, squareHeight))
}

// rungs on one layer, rails resting on them
@MainActor final class PaperLadder {
    let root = Entity(), n: Int
    private let rails = Entity(), rungs: [Entity]
    private var shown = -1.0
    init(_ n: Int) {
        self.n = n
        let a = at(n), b = at(ladders[n]!)
        rungs = (1..<Int((hypot(b.x - a.x, b.y - a.y) / 17).rounded())).map { _ in
            var rung = Path()
            rung.line(0, -10, 0, 10)
            return cut(rung.outlined(4), 0xFFF3D6)
        }
        (rungs + [rails]).forEach { root.addChild($0) }
    }
    func update(_ game: Game) {
        let q = game.ladder[n]!
        if q == shown { return }
        shown = q
        let l = game.ladderPose(n)
        // it lifts off the board while it swings
        root.position = spot(l.x, l.y, boardTop + 2 + 24 * sin(l.swing * .pi))
        root.orientation = turn(-l.angle * 180 / .pi, upward) * turn(12 * sin(l.swing * .pi), toYou)
        var sides = Path()
        sides.line(0, l.half, l.grown, l.half)
        sides.line(0, -l.half, l.grown, -l.half)
        rails.children.removeAll()
        rails.addChild(cut(sides.outlined(5), 0x6B4128).up(1.5))
        for (i, rung) in rungs.enumerated() {
            rung.isEnabled = i < l.rungs.count
            if !rung.isEnabled { continue }
            let (d, w, wonk) = l.rungs[i]
            rung.position = SIMD3(Float(d), 0, 0)
            rung.scale.z = Float(l.half * w / 10)
            rung.orientation = turn(wonk * 5, upward)
        }
    }
}

// a strip of flat paper that follows the snake's spine, with the stripes printed on
private struct Ribbon {
    var spots: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], corners: [UInt32] = [], colors: [UInt32] = []

    private mutating func face(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, _ normal: SIMD3<Float>, _ color: UInt32 = 0) {
        let i = UInt32(spots.count)
        spots += [a, b, c, d]
        normals += [normal, normal, normal, normal]
        corners += [i, i + 1, i + 2, i, i + 2, i + 3]
        colors += [color, color]
    }
    // left and right are the two edges of the strip
    init(_ left: [SIMD3<Float>], _ right: [SIMD3<Float>]) {
        let high = upward * Float(sheet)
        for k in 0..<left.count - 1 {
            let a = left[k], b = left[k + 1], c = right[k + 1], d = right[k], out = normalize(a - d + SIMD3(0, 0, 0.0001))
            let striped = k >= 5 && k < left.count - 3 && (k - 5) % 6 < 2
            face(a + high, b + high, c + high, d + high, upward, striped ? 1 : 0)
            face(a, b, b + high, a + high, out)
            face(d, c, c + high, d + high, -out)
        }
        let a = left.last!, d = right.last!
        face(a, d, d + high, a + high, cross(normalize(a - d + SIMD3(0, 0, 0.0001)), upward))
    }
    @MainActor var mesh: MeshResource? {
        var d = MeshDescriptor()
        d.positions = .init(spots)
        d.normals = .init(normals)
        d.primitives = .triangles(corners)
        d.materials = .perFace(colors)
        return try? .generate(from: [d])
    }
}

// one strip of paper, with a face printed on the end
@MainActor final class PaperSnake {
    let root = Entity(), n: Int
    private let body = ModelEntity(), head = Entity(), awake: Entity, asleep: Entity, tongue: Entity, zs: [Entity]
    private let colors: [PhysicallyBasedMaterial], layer: Double
    private var shown: [Double] = [], high = 0.0

    init(_ n: Int) {
        self.n = n
        layer = Double(heads.firstIndex(of: n)!) * 0.7
        let (skin, stripe) = skins[heads.firstIndex(of: n)! % 5]
        colors = [paperColor(skin), paperColor(stripe)]
        var fork = Path()
        fork.line(-8, 0, 0, 0)
        fork.line(0, 0, 4, -4)
        fork.line(0, 0, 4, 4)
        tongue = cut(fork.outlined(2.2), 0xC8402E)
        func face(_ open: Bool) -> Entity {
            cut(svg(snakeHead), skin, print: Print(CGRect(x: -20, y: -20, width: 40, height: 40), on: skin) { drawHead($0, skin, open: open) })
        }
        awake = Entity([face(true), tongue])
        asleep = face(false)
        zs = [12.0, 9].map { cut(Path("z", size: $0, centered: true), 0x6B5A4C, standing: true) }
        [asleep, awake].forEach { head.addChild($0) }
        ([body, head] + zs).forEach { root.addChild($0) }
    }

    func update(_ game: Game, _ time: Double, facing: simd_quatf) {
        let s = game.snake[n]!, t = clamp(s.awake), pose = game.snakePose(n, time), home = at(n)
        // when it wakes up it slides over the ladders, and over you when it eats you
        high += ((game.eating == n ? 17 : 1.5 + t * (4 + layer)) - high) * 0.2
        root.position = spot(home.x, home.y, boardTop + high + s.peek * 2)
        let now = [s.awake, s.lunge, s.bulge]
        if now != shown { shown = now; fold(pose.spine) }
        let b = pose.open ? 1 : Float(1 + 0.05 * wave(time + Double(n) * 0.37, 2.8)) // breathing
        body.scale = SIMD3(b, 1, b)
        head.position = SIMD3(Float(pose.x - home.x) * b, 0.2, Float(pose.y - home.y) * b)
        head.orientation = turn(-pose.angle, upward)
        head.scale = SIMD3(Float(pose.size), 1, Float(pose.size))
        awake.isEnabled = pose.open
        asleep.isEnabled = !pose.open
        tongue.position = SIMD3(Float(15 + pose.tongue), -0.2, 0)
        for (i, z) in zs.enumerated() {
            let q = ((time + Double(n) * 0.5 + Double(i) * 1.2) / 2.4).truncatingRemainder(dividingBy: 1)
            z.fade = pose.open || time == 0 ? 0 : q < 0.25 ? q * 3 : 1 - q
            z.position = SIMD3(Float(15 + 7 * q), Float(10 + 24 * q), -8)
            z.orientation = facing
        }
    }

    private func fold(_ p: [SIMD3<Double>]) {
        let home = at(n)
        var left: [SIMD3<Float>] = [], right: [SIMD3<Float>] = []
        for k in p.indices {
            let a = p[max(0, k - 1)], b = p[min(p.count - 1, k + 1)], l = max(hypot(b.x - a.x, b.y - a.y), 0.001)
            let middle = SIMD3(Float(p[k].x - home.x), 0, Float(p[k].y - home.y)), out = SIMD3(Float(-(b.y - a.y) / l), 0, Float((b.x - a.x) / l)) * Float(p[k].z)
            left.append(middle + out)
            right.append(middle - out)
        }
        if let mesh = Ribbon(left, right).mesh { body.model = ModelComponent(mesh: mesh, materials: colors) }
    }
}

// the lotus is one piece of paper too, printed with the flat one.
// the open flower is on its other side, so at the end it flips over to bloom
@MainActor final class PaperLotus {
    let root = Entity()
    private let card = Entity(), bud: Entity, flower: Entity
    private var open = 0.0, high = 5.0

    init() {
        func side(_ shapes: [Path], open: Bool) -> Entity {
            let print = Print(CGRect(x: -48, y: -52, width: 96, height: 96), on: 0xFFF8EA) { drawLotus($0, .ok, 0, open: open) }
            return cut(shapes.reduce(Path()) { $0.union($1) }.fatter(7), 0xFFF8EA, print: print)
        }
        let leaves = [Lotus.leafL, Lotus.leafR].map(svg)
        let petals = [-80.0, -48, -16, 16, 48, 80].map { svg(Lotus.petal).moved(0, -6).applying(CGAffineTransform(rotationAngle: $0 * .pi / 180)).moved(0, 6) }
        bud = side(leaves + [Lotus.middle, Lotus.left, Lotus.right].map(svg), open: false)
        flower = side(leaves + petals, open: true)
        flower.orientation = turn(180, toYou)
        [bud, flower].forEach { card.addChild($0) }
        root.addChild(card)
    }

    func update(_ game: Game, _ time: Double) {
        // stay on top of any snake that's awake
        high += ((game.snake.values.contains { $0.awake > 0.05 } ? 14 : 5) - high) * 0.15
        let p = game.pin, size = 0.85, scared = game.mood == .scared, breath = scared ? 0 : (wave(time, 2.8) - 0.5) * 0.04
        open += ((game.mood == .happy && game.pos == moksha ? 1 : 0) - open) * 0.07
        // it squashes towards the bottom of the flower, like the flat one
        let wide = p.sx * (1 + breath), tall = p.sy * (1 - breath)
        root.position = spot(p.x + (scared ? sin(time * 45) * 1.5 : 0), p.y + 24 - 18.7 * tall, boardTop + high + p.lift + 26 * sin(open * .pi))
        root.orientation = turn(-p.turn, upward)
        root.scale = SIMD3(Float(wide * size), Float(size), Float(tall * size))
        root.fade = game.pinOpacity
        card.orientation = turn(open * 180, toYou)
        bud.isEnabled = open < 0.5
        flower.isEnabled = !bud.isEnabled
    }
}

// one piece of paper, printed on both sides
@MainActor final class PaperShell {
    let root = Entity()
    private let shell: Entity, glowing: Entity

    init() {
        func face(_ up: Bool, on color: UInt32) -> Print { Print(CGRect(x: -40, y: -40, width: 80, height: 80), on: color) { drawShell($0, up: up) } }
        let outline = svg(Shell.outline)
        shell = cut(outline, 0xFFF3DC, print: face(true, on: 0xFFF3DC), back: face(false, on: 0xE2A35C)).up(-sheet / 2)
        glowing = cut(outline.fatter(9), 0xF08A2C, print: face(true, on: 0xF08A2C)).up(-sheet / 2)
        let both = Entity([shell, glowing])
        both.scale = SIMD3(0.84, 1, 0.84)
        root.addChild(both)
    }
    func update(_ c: Cowrie) {
        root.transform = PaperShell.lying(c)
        shell.isEnabled = !c.lit
        glowing.isEnabled = c.lit
    }
    static func lying(_ c: Cowrie) -> Transform {
        Transform(scale: SIMD3(repeating: Float(c.size)), rotation: turn(-c.turn, upward) * turn(c.up ? 0 : 180, toYou), translation: spot(c.x, c.y, matTop + 4.5))
    }
}

// what it says, on a card that turns to face you
@MainActor final class PaperBubble {
    let root = Entity()
    private var text = ""
    func show(_ s: String, _ p: SIMD3<Float>, size: Double, opacity: Double, facing: simd_quatf) {
        if s != text {
            text = s
            root.children.removeAll()
            let w = textWidth(s, 24) / 2 + 20
            let card = Path(polygon: [CGPoint(x: -w, y: -50), CGPoint(x: -w * 0.4, y: -54), CGPoint(x: w * 0.4, y: -52), CGPoint(x: w, y: -49), CGPoint(x: w + 2, y: -30), CGPoint(x: w - 1, y: -14),
                                      CGPoint(x: 10, y: -11), CGPoint(x: 0, y: 2), CGPoint(x: -10, y: -11), CGPoint(x: -w + 1, y: -13), CGPoint(x: -w - 2, y: -30)])
            let print = Print(CGRect(x: -w - 8, y: -62, width: w * 2 + 16, height: 72), on: ink, scale: 6) { $0.text(s, 0, -24, 24, cream, centered: true) }
            root.addChild(cut(card.fatter(6), ink, standing: true, print: print))
        }
        root.position = p
        root.orientation = facing
        root.scale = SIMD3(repeating: Float(size))
        root.fade = opacity
    }
}
