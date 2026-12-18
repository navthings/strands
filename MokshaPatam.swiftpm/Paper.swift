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
let squareHeight = 8.0, boardTop = squareHeight + sheet

@MainActor func paperColor(_ hex: UInt32) -> PhysicallyBasedMaterial {
    var m = PhysicallyBasedMaterial()
    m.baseColor = .init(tint: UIColor(Color(hex)))
    m.roughness = 1.0
    m.specular = 0.1
    m.faceCulling = .none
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
    var fade: Double {
        get { Double(components[OpacityComponent.self]?.opacity ?? 1) }
        set {
            isEnabled = newValue > 0.01
            if newValue < 1 { components.set(OpacityComponent(opacity: Float(newValue))) } else { components.remove(OpacityComponent.self) }
        }
    }
}

// a drawing printed on the top of a piece
struct Print {
    let ink: PhysicallyBasedMaterial, area: CGRect
    @MainActor init(_ image: UIImage?, _ area: CGRect) {
        var m = paperColor(paper)
        if let image = image?.cgImage, let texture = try? TextureResource(image: image, options: .init(semantic: .color)) {
            m.baseColor = .init(tint: .white, texture: .init(texture))
        }
        (ink, self.area) = (m, area)
    }
    // line the drawing up with the shape
    @MainActor func wrap(_ mesh: MeshResource, _ big: Double) {
        var contents = mesh.contents
        contents.models = MeshModelCollection(contents.models.map { model in
            var model = model
            model.parts = MeshPartCollection(model.parts.map { part in
                var part = part
                part.textureCoordinates = MeshBuffer(part.positions.map {
                    SIMD2(Float((Double($0.x) / big - area.minX) / area.width), Float(1 - (-Double($0.y) / big - area.minY) / area.height))
                })
                return part
            })
            return model
        })
        try? mesh.replace(with: contents)
    }
}

// cut a shape out of paper. it lies flat, or stands up facing you
@MainActor func cut(_ shape: Path, _ color: UInt32, standing: Bool = false, print: Print? = nil) -> Entity {
    let big = 20.0 // cut it 20 times bigger then shrink it, small shapes come out broken
    var o = MeshResource.ShapeExtrusionOptions()
    o.extrusionMethod = .linear(depth: Float((sheet - 0.44) * big))
    o.boundaryResolution = .uniformSegmentsPerSpan(segmentCount: 6)
    o.chamferRadius = Float(0.22 * big) // a slightly soft edge
    o.chamferResolution = .uniformSegmentsPerSpan(segmentCount: 2)
    o.materialAssignment = .init(front: 0, back: 0, extrusion: 1, frontChamfer: 1, backChamfer: 1)
    // one mesh per loose bit, it drops some of them otherwise
    let bits = shape.applying(CGAffineTransform(scaleX: big, y: -big)).cgPath.componentsSeparated().compactMap { try? MeshResource(extruding: Path($0), extrusionOptions: o) }
    if let print { bits.forEach { print.wrap($0, big) } }
    let piece = Entity(bits.map { ModelEntity(mesh: $0, materials: [print?.ink ?? paperColor(color), paperColor(lighter(color))]).forward(Double(-$0.bounds.min.z)) })
    piece.scale = SIMD3(repeating: Float(1 / big))
    if !standing { piece.orientation = turn(-90, across) }
    return Entity([piece])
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
    let stitches = Path(roundedRect: mat.insetBy(dx: 9, dy: 9), cornerRadius: 9, style: .circular).outlined(2.4, dash: [8, 7])
    return Entity([cut(matPaper.moved(-matX, -matY), 0x394A70), cut(stitches.moved(-matX, -matY), 0xF0C56B).up(2.2)]).at(spot(matX, matY, squareHeight))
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

// a strip of flat paper that follows the snake's spine
private struct Ribbon {
    var spots: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], corners: [UInt32] = []

    private mutating func face(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, _ normal: SIMD3<Float>) {
        let i = UInt32(spots.count)
        spots += [a, b, c, d]
        normals += [normal, normal, normal, normal]
        corners += [i, i + 1, i + 2, i, i + 2, i + 3]
    }
    // left and right are the two edges of the strip
    mutating func add(_ left: ArraySlice<SIMD3<Float>>, _ right: ArraySlice<SIMD3<Float>>, height: Double) {
        let low = upward * Float(height), high = upward * Float(height + sheet)
        for k in left.indices.dropLast() {
            let a = left[k], b = left[k + 1], c = right[k + 1], d = right[k], out = normalize(a - d + SIMD3(0, 0, 0.0001))
            face(a + high, b + high, c + high, d + high, upward)
            face(a + low, b + low, b + high, a + high, out)
            face(d + low, c + low, c + high, d + high, -out)
        }
        for (k, way) in [(left.startIndex, Float(-1)), (left.endIndex - 1, 1)] { // the two ends
            let a = left[k], d = right[k], along = cross(normalize(a - d + SIMD3(0, 0, 0.0001)), upward) * way
            face(a + low, d + low, d + high, a + high, along)
        }
    }
    @MainActor func show(_ piece: ModelEntity, _ color: PhysicallyBasedMaterial) {
        var d = MeshDescriptor()
        d.positions = .init(spots)
        d.normals = .init(normals)
        d.primitives = .triangles(corners)
        if let mesh = try? MeshResource.generate(from: [d]) { piece.model = ModelComponent(mesh: mesh, materials: [color]) }
    }
}

// body, stripes, head and eyes, each on its own layer
@MainActor final class PaperSnake {
    let root = Entity(), n: Int
    private let body = ModelEntity(), stripes = ModelEntity(), head = Entity(), awake: Entity, asleep: Entity, tongue: Entity, zs: [Entity]
    private let colors: (UInt32, UInt32), bodyColor: PhysicallyBasedMaterial, stripeColor: PhysicallyBasedMaterial, layer: Double
    private var shown: [Double] = []

    init(_ n: Int) {
        self.n = n
        layer = Double(heads.firstIndex(of: n)!) * 1.6
        colors = skins[heads.firstIndex(of: n)! % 5]
        bodyColor = paperColor(colors.0)
        stripeColor = paperColor(colors.1)
        var lids = Path(), fork = Path()
        for side in [1.0, -1.0] {
            lids.move(to: CGPoint(x: 1.5, y: side * 6))
            lids.addQuadCurve(to: CGPoint(x: 7.5, y: side * 6), control: CGPoint(x: 4.5, y: side * 9.4))
        }
        fork.line(-8, 0, 0, 0)
        fork.line(0, 0, 4, -4)
        fork.line(0, 0, 4, 4)
        tongue = cut(fork.outlined(2.2), 0xC8402E)
        asleep = cut(lids.outlined(1.8), 0xFFF8EA).up(2.2)
        awake = Entity([1.0, -1.0].flatMap { side in [
            cut(Path(dot: 4.2, x: 4, y: side * 6), 0xFFF8EA).up(2.2), cut(Path(dot: 2.1, x: 5.4, y: side * 6), ink).up(4),
        ] } + [tongue])
        zs = [12.0, 9].map { cut(Path("z", size: $0, centered: true), 0x6B5A4C, standing: true) }
        [cut(svg("M-9 -9C0 -14 16 -11 17 0C16 11 0 14 -9 9Z"), colors.0), asleep, awake].forEach { head.addChild($0) }
        ([body, stripes, head] + zs).forEach { root.addChild($0) }
    }

    func update(_ game: Game, _ time: Double, facing: simd_quatf) {
        let s = game.snake[n]!, t = min(1, s.awake), pose = game.snakePose(n, time), home = at(n)
        // when it wakes up it slides out above everything else
        root.position = spot(home.x, home.y, boardTop + 1.5 + max(0, t) * (8 + layer) + s.peek * 2)
        let now = [s.awake, s.lunge, s.bulge]
        if now != shown { shown = now; fold(pose.spine) }
        let b = pose.open ? 1 : Float(1 + 0.05 * wave(time + Double(n) * 0.37, 2.8)) // breathing
        body.scale = SIMD3(b, 1, b)
        stripes.scale = body.scale
        head.position = SIMD3(Float(pose.x - home.x) * b, Float(2 + 2.2 + s.peek * 2), Float(pose.y - home.y) * b)
        head.orientation = turn(-pose.angle, upward)
        head.scale = SIMD3(Float(pose.size), 1, Float(pose.size))
        awake.isEnabled = pose.open
        asleep.isEnabled = !pose.open
        tongue.position = SIMD3(Float(15 + pose.tongue), -1, 0)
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
        var skin = Ribbon(), bands = Ribbon()
        skin.add(left[...], right[...], height: 0)
        for k in stride(from: 5, to: p.count - 3, by: 6) { bands.add(left[k...k + 2], right[k...k + 2], height: 2) }
        skin.show(body, bodyColor)
        bands.show(stripes, stripeColor)
    }
}

// the lotus is one piece of paper too, printed with the flat one.
// the open flower is on its other side, so at the end it flips over to bloom
@MainActor final class PaperLotus {
    let root = Entity()
    private let card = Entity(), bud: Entity, flower: Entity
    private var open = 0.0

    init() {
        func side(_ shapes: [Path], open: Bool) -> Entity {
            let area = CGRect(x: -48, y: -52, width: 96, height: 96)
            let drawing = ImageRenderer(content: Canvas { ctx, _ in drawLotus(ctx.moved(48, 52), .ok, 0, open: open) }.frame(width: 96, height: 96).background(Color(0xFFF8EA)))
            drawing.scale = 8
            return cut(shapes.reduce(Path()) { $0.union($1) }.fatter(7), 0xFFF8EA, print: Print(drawing.uiImage, area))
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
        let p = game.pin, size = 0.85, scared = game.mood == .scared, breath = scared ? 0 : (wave(time, 2.8) - 0.5) * 0.04
        open += ((game.mood == .happy && game.pos == moksha ? 1 : 0) - open) * 0.07
        // it squashes towards the bottom of the flower, like the flat one
        let wide = p.sx * (1 + breath), tall = p.sy * (1 - breath)
        root.position = spot(p.x + (scared ? sin(time * 45) * 1.5 : 0), p.y + 24 - 18.7 * tall, boardTop + 4 + p.lift + 26 * sin(open * .pi))
        root.orientation = turn(-p.turn, upward)
        root.scale = SIMD3(Float(wide * size), Float(size), Float(tall * size))
        root.fade = game.pinOpacity
        card.orientation = turn(open * 180, toYou)
        bud.isEnabled = open < 0.5
        flower.isEnabled = !bud.isEnabled
    }
}

// two faces back to back, with their details held off them
@MainActor final class PaperShell {
    let root = Entity()
    private let shell: Entity, glow: Entity

    init() {
        let outline = svg(Shell.outline)
        let mouth = Entity([cut(outline, 0xFFF3DC).up(0.2), cut(svg(Shell.shade), 0xF3D3B0).up(2.4), cut(svg(Shell.mouth), 0x7C3325).up(2.4), cut(Shell.teeth.outlined(2.3), 0xFFF3DC).up(4.6)])
        let spots = Shell.spots.reduce(Path()) { $0.union(Path(dot: $1.2, x: $1.0, y: $1.1)) }
        let back = Entity([cut(outline, 0xE2A35C).up(0.2), cut(svg(Shell.back), 0xB96A35).up(2.4), cut(svg(Shell.shine).outlined(3), 0xFFE9C4).up(2.4), cut(spots, 0xF6CF8F).up(4.6)])
        back.orientation = turn(180, toYou)
        glow = cut(outline.fatter(9), 0xF08A2C).up(-sheet / 2)
        shell = Entity([mouth, back, glow])
        shell.scale = SIMD3(repeating: 0.84)
        root.addChild(shell)
    }
    func update(_ c: Cowrie) {
        root.position = spot(c.x, c.y, squareHeight + sheet + 7 + c.lift)
        root.orientation = turn(-c.turn, upward) * turn((c.up ? 0 : 180) + acos(clamp(abs(c.flip))) * 180 / .pi, toYou)
        root.scale = SIMD3(repeating: Float(c.size))
        glow.isEnabled = c.lit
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
            root.addChild(cut(card.fatter(6), ink, standing: true))
            root.addChild(cut(Path(s, size: 24, centered: true).moved(0, -24), cream, standing: true).forward(gap))
        }
        root.position = p
        root.orientation = facing
        root.scale = SIMD3(repeating: Float(size))
        root.fade = opacity
    }
}
