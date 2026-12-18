import ARKit
import AVFoundation
import Combine
import RealityKit
import SwiftUI

// the simulator has no camera, so it gets a pretend table
#if targetEnvironment(simulator)
let pretend = true
#else
let pretend = false
#endif
let canTable = pretend || ARWorldTrackingConfiguration.isSupported

// the whole board in paper. it just copies what the game is doing every frame
@MainActor final class PaperBoard {
    let root = Entity(), size: Float = 0.0006 // how big one step of the page is, in meters
    private let game: Game, roller = Roller()
    private var tiles: [Entity] = [], ladderPapers: [PaperLadder] = [], snakePapers: [PaperSnake] = [], shells: [PaperShell] = []
    private let lotus = PaperLotus(), bubble = PaperBubble(), tip = PaperBubble(), mat = paperMat().flat()
    private let ladderBox = Entity(), snakeBox = Entity(), shellBox = Entity()
    private var puffs: [Int: Entity] = [:], puffPapers: [String: Entity] = [:], shown = [Tile?](repeating: nil, count: 72)

    init(_ game: Game) {
        self.game = game
        root.scale = SIMD3(repeating: size)
        [paperSheets().flat(), mat, ladderBox, snakeBox, shellBox, roller.root, lotus.root, bubble.root, tip.root].forEach { root.addChild($0) }
    }

    // cutting everything out takes a moment, so do it bit by bit and the camera doesn't freeze
    func build() async {
        var began = Date.now
        func rest() async {
            if Date.now.timeIntervalSince(began) < 0.007 { return }
            try? await Task.sleep(for: .milliseconds(4))
            began = .now
        }
        let print = Print(game.printSquares(4), CGRect(origin: .zero, size: page))
        for n in 1...72 {
            let tile = paperTile(n, print).flat()
            tile.fade = 0
            tiles.append(tile)
            root.addChild(tile)
            await rest()
        }
        for n in feet { let l = PaperLadder(n); ladderPapers.append(l); ladderBox.addChild(l.root); await rest() }
        for n in heads { let s = PaperSnake(n); snakePapers.append(s); snakeBox.addChild(s.root); await rest() }
        for _ in 0..<6 { let s = PaperShell(); shells.append(s); shellBox.addChild(s.root); await rest() }
        game.roll = { [roller] old, new in await roller.roll(old, new) }
    }

    // facing: which way a card has to point to face you
    func update(_ time: Double, facing: simd_quatf) {
        // the squares are level with the table, not sitting on top of it, so it doesn't look like it floats
        root.position = SIMD3(Float(game.shake.x), pretend ? 0 : -Float(squareHeight), Float(game.shake.y)) * size
        for (i, paper) in tiles.enumerated() {
            let t = game.tiles[i], p = at(i + 1)
            if shown[i] == t { continue } // most of them are just sitting there
            shown[i] = t
            paper.fade = t.opacity
            paper.position = spot(p.x, p.y, squareHeight + (t.opacity < 1 ? t.dy * 4 : -t.dy))
        }
        ladderBox.fade = game.ladderOpacity
        snakeBox.fade = game.snakeOpacity
        mat.fade = game.matOpacity
        mat.scale = SIMD3(repeating: Float(game.matSize))
        shellBox.fade = game.cowrieOpacity
        ladderPapers.forEach { $0.update(game) }
        snakePapers.forEach { $0.update(game, time, facing: facing) }
        for (i, shell) in shells.enumerated() {
            if roller.rolling { shell.root.transform = roller.pose(i) } else { shell.update(game.cowries[i]) }
        }
        lotus.update(game, time)
        if let b = game.bubble {
            bubble.show(b.text, spot(b.at.x, b.at.y - 26, boardTop + 12), size: b.size, opacity: b.opacity, facing: facing)
        } else { bubble.root.isEnabled = false }
        if let n = game.tip {
            tip.show("\(n) · \(name(n))", spot(at(n).x, at(n).y, boardTop + 14), size: 0.8, opacity: game.tipOpacity, facing: facing)
        }
        for (id, dot) in puffs where game.puffs[id] == nil { dot.removeFromParent(); puffs[id] = nil }
        for (id, p) in game.puffs {
            let dot = puffs[id] ?? puffPaper(p), e = easeOut(p.t)
            if puffs[id] == nil { puffs[id] = dot; root.addChild(dot) }
            dot.position = spot(p.x + cos(p.angle) * 30 * e, p.y - 18 + sin(p.angle) * 30 * e, boardTop + 3 + 12 * sin(p.t * .pi))
            dot.scale = SIMD3(repeating: Float(mix(1, 0.3, e)))
            dot.fade = 1 - e
        }
    }
    private func puffPaper(_ p: Puff) -> Entity {
        let key = "\(p.r) \(p.color)", dot = puffPapers[key] ?? cut(Path(dot: p.r), p.color)
        puffPapers[key] = dot
        return dot.clone(recursive: true)
    }
}

// throws the cowries with real physics. the game picks how many land mouth up,
// so each one is thrown with the right spin to land that way
@MainActor final class Roller {
    let root = Entity()
    private(set) var rolling = false
    private let big = 150.0 // physics hates tiny things, so in here everything is bigger
    private var bodies: [Entity] = [], ends: [Transform]?, landing = 0.0
    private let shape: ShapeResource, paper = PhysicsMaterialResource.generate(friction: 0.7, restitution: 0.25)
    private var gravity: Double { 9.8 }

    init() {
        var edge: [SIMD3<Float>] = []
        svg(Shell.outline).outlined(0.1).cgPath.flattened(threshold: 1).applyWithBlock { e in
            let p = e.pointee.points[0]
            if e.pointee.type != .closeSubpath { for side in [-2.5, 2.5] { edge.append(SIMD3(Float(p.x * 0.84), Float(side), Float(p.y * 0.84)) / 150) } }
        }
        shape = .generateConvex(from: edge)
        root.position = spot(matX, matY, matTop + 2)
        root.scale = SIMD3(repeating: Float(big))
        root.components.set(PhysicsSimulationComponent())
        // the mat, and walls you can't see just inside the stitches
        func wall(_ w: Double, _ h: Double, _ d: Double, _ x: Double, _ y: Double, _ z: Double) {
            let box = Entity().at(SIMD3(Float(x / big), Float(y / big), Float(z / big)))
            box.components.set(CollisionComponent(shapes: [.generateBox(size: SIMD3(Float(w / big), Float(h / big), Float(d / big)))]))
            box.components.set(PhysicsBodyComponent(massProperties: .default, material: paper, mode: .static))
            root.addChild(box)
        }
        wall(600, 60, 800, 0, -30, 0)
        for side in [-1.0, 1] {
            wall(60, 900, 800, side * 91, 450, 0)
            wall(600, 900, 60, 0, 450, side * 169)
        }
    }

    func pose(_ i: Int) -> Transform {
        let now = Transform(scale: .one, rotation: bodies[i].orientation, translation: bodies[i].position * Float(big) + root.position)
        guard let end = ends?[i] else { return now }
        let q = Float(smooth(landing))
        return Transform(scale: .one, rotation: simd_slerp(now.rotation, end.rotation, q), translation: simd_mix(now.translation, end.translation, SIMD3(repeating: q)))
    }

    func roll(_ old: [Cowrie], _ new: [Cowrie]) async -> [Cowrie] {
        bodies = old.map { c in
            let body = Entity(), start = PaperShell.lying(c)
            body.position = (start.translation - root.position) / Float(big)
            body.orientation = start.rotation
            body.components.set(CollisionComponent(shapes: [shape]))
            var physics = PhysicsBodyComponent(shapes: [shape], mass: 0.1, material: paper)
            physics.isContinuousCollisionDetectionEnabled = true
            physics.linearDamping = 0
            physics.angularDamping = 0
            body.components.set(physics)
            root.addChild(body)
            return body
        }
        rolling = true
        for i in 0..<6 {
            let flips = (new[i].up != old[i].up ? 1.0 : 2) + (Bool.random() ? 2 : 0)
            fling(i, to: CGPoint(x: new[i].x, y: new[i].y), flips: flips, seconds: .random(in: 0.7...0.95))
        }
        await settle()
        // one that rolled onto the wrong side hops over
        for _ in 0..<3 {
            let wrong = (0..<6).filter { isUp($0) != new[$0].up }
            if wrong.isEmpty { break }
            for i in wrong { fling(i, to: middle(i), flips: 1, seconds: 0.45) }
            await settle()
        }

        var out = (0..<6).map { i in
            let way = bodies[i].orientation.act(toYou), p = middle(i)
            return Cowrie(up: new[i].up, x: p.x, y: p.y, turn: Double(atan2(-way.x, way.z)) * 180 / .pi)
        }
        // slide any that landed on each other apart
        for _ in 0..<20 {
            for i in 0..<6 {
                for j in 0..<i {
                    let dx = out[i].x - out[j].x, dy = out[i].y - out[j].y, d = max(hypot(dx, dy), 0.1), push = max(0, 50 - d) / 2
                    out[i].x += dx / d * push; out[i].y += dy / d * push
                    out[j].x -= dx / d * push; out[j].y -= dy / d * push
                }
                out[i].x = min(max(out[i].x, matX - 38), matX + 38)
                out[i].y = min(max(out[i].y, matY - 112), matY + 112)
            }
        }
        for body in bodies { body.components.remove(PhysicsBodyComponent.self) }
        ends = out.map(PaperShell.lying)
        let began = Date.now
        repeat {
            landing = clamp(Date.now.timeIntervalSince(began) / 0.22)
            try? await Task.sleep(for: .milliseconds(8))
        } while landing < 1
        rolling = false
        ends = nil
        landing = 0
        bodies.forEach { $0.removeFromParent() }
        bodies = []
        return out
    }

    private func middle(_ i: Int) -> CGPoint { CGPoint(x: matX + Double(bodies[i].position.x) * big, y: matY + Double(bodies[i].position.z) * big) }
    private func isUp(_ i: Int) -> Bool { bodies[i].orientation.act(upward).y > 0 }

    // throw one so it's flat again, on the side we want, right as it comes down
    private func fling(_ i: Int, to p: CGPoint, flips: Double, seconds: Double) {
        let from = middle(i), way = Bool.random() ? 1.0 : -1, long = bodies[i].orientation.act(toYou)
        let angle = flips * .pi + .random(in: -0.2...0.2)
        bodies[i].components.set(PhysicsMotionComponent(
            linearVelocity: SIMD3(Float((p.x - from.x) / big / seconds), Float(gravity * seconds / 2), Float((p.y - from.y) / big / seconds)),
            angularVelocity: long * Float(way * angle / seconds)))
    }

    // wait for them to stop
    private func settle() async {
        let began = Date.now
        var still = 0
        while still < 8, Date.now.timeIntervalSince(began) < 3 {
            try? await Task.sleep(for: .milliseconds(16))
            let moving = bodies.contains {
                guard let m = $0.components[PhysicsMotionComponent.self] else { return false }
                return length(m.linearVelocity) > 0.06 || length(m.angularVelocity) > 0.5
            }
            still = moving || Date.now.timeIntervalSince(began) < 0.3 ? 0 : still + 1
        }
    }
}

// finds your table and puts the board on it
@MainActor @Observable final class Table {
    enum Stage { case looking, found, placed, blocked }
    private(set) var stage = Stage.looking
    private(set) var ready = false
    private(set) var solid = false
    private(set) var help = "waking up the camera..."
    @ObservationIgnored let view = ARView(frame: .zero, cameraMode: pretend ? .nonAR : .ar, automaticallyConfigureSession: false)
    private let game: Game, board: PaperBoard
    private let stand = Entity() // the board, its light and its shadow
    @ObservationIgnored private var anchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private var still = false
    @ObservationIgnored private var started = Date.now
    @ObservationIgnored private var helped = Date.distantPast
    @ObservationIgnored private var height: Float? // of the table
    @ObservationIgnored private var heights: [Float] = []
    @ObservationIgnored private var measured = false // they're from a surface arkit found, not guesses
    @ObservationIgnored private var sure = false
    @ObservationIgnored private var found: Date?

    init(_ game: Game) {
        self.game = game
        board = PaperBoard(game)
        stand.addChild(board.root)
        let sun = DirectionalLight()
        sun.light.intensity = 1900
        sun.shadow = .init(shadowProjection: .fixed(zNear: 0.3, zFar: 2, orthographicScale: 0.56), depthBias: 0.8)
        stand.addChild(sun)
        sun.look(at: .zero, from: SIMD3(-0.7, 1, -0.45), relativeTo: stand)
        stand.isEnabled = false
        anchor.addChild(stand)
        view.scene.addAnchor(anchor)
        // its own soft light, so the paper doesn't change color as the camera sees more of the room
        view.renderOptions = [.disableMotionBlur, .disableDepthOfField, .disableGroundingShadows, .disableAREnvironmentLighting]
        let light = ImageRenderer(content: LinearGradient(colors: [.white, Color(0xF4EEE4), Color(0xB9AA98)], startPoint: .top, endPoint: .bottom).frame(width: 512, height: 256))
        view.environment.lighting.resource = light.cgImage.flatMap { try? EnvironmentResource(equirectangular: $0) }
        view.environment.lighting.intensityExponent = -0.3
        if pretend { pretendTable() }
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.frame() }
    }

    func start(still: Bool) async {
        self.still = still
        if !pretend {
            guard await AVCaptureDevice.requestAccess(for: .video) else { stage = .blocked; return }
            let look = ARWorldTrackingConfiguration()
            look.planeDetection = .horizontal
            view.session.run(look)
            started = .now
        }
        await board.build()
        ready = true
    }
    func stop() {
        updates = nil
        if !pretend { view.session.pause() }
    }

    private func frame() {
        if stage == .looking || stage == .found { follow() }
        if stage == .looking { explain() }
        if stage == .placed, !sure { settle() }
        game.tick(.now)
        board.update(still ? 0 : Date.now.timeIntervalSinceReferenceDate, facing: stand.orientation(relativeTo: nil).inverse * view.cameraTransform.rotation)
    }

    // say what it's waiting for, but don't flicker between messages
    private func explain() {
        if Date.now.timeIntervalSince(helped) < 1.5 { return }
        let now = switch view.session.currentFrame?.camera.trackingState {
        case nil, .notAvailable: "waking up the camera..."
        case .limited(.excessiveMotion): "woah, slow down a bit"
        case .limited(.insufficientFeatures): "it's hard to see here, is there more light?"
        default: Date.now.timeIntervalSince(started) < 9 ? "point me at your table and move side to side, slowly" : "still looking... try getting the edge of the table in view"
        }
        if now != help { help = now; helped = .now }
    }

    // before you put it down, the board sticks to wherever the middle of the screen is pointing
    private func follow() {
        let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY), eye = view.cameraTransform
        guard let aim = view.ray(through: middle) else { return }
        if pretend {
            height = 0
            sure = true
        } else if let real = view.raycast(from: middle, allowing: .existingPlaneGeometry, alignment: .horizontal).first {
            sure = measure(real.worldTransform.columns.3.y, real: true)
        } else if !measured {
            // no real surface yet, so go with the middle of a few guesses
            let guesses = [(0.0, 0.0), (-120, 0), (120, 0), (0, 90), (0, -90)].compactMap {
                view.raycast(from: CGPoint(x: middle.x + $0.0, y: middle.y + $0.1), allowing: .estimatedPlane, alignment: .horizontal).first?.worldTransform.columns.3.y
            }.sorted()
            if !guesses.isEmpty { _ = measure(guesses[guesses.count / 2], real: false) }
        }
        guard let height else { return }
        if found == nil { found = .now }
        // only let you put it down once the height is right, so it never has to move after. don't make you wait forever though
        let good = sure || Date.now.timeIntervalSince(found!) > 6
        if good != solid { solid = good }
        // follow the line from the camera down to the table, but not off into the distance
        let flat = SIMD3(aim.direction.x, 0, aim.direction.z), drop = height - aim.origin.y
        let t = aim.direction.y < -0.01 && drop < 0 ? drop / aim.direction.y : .infinity
        let away = min(length(flat) * t, 1.5), way = length(flat) > 0.001 ? normalize(flat) : .zero
        let to = SIMD3(aim.origin.x, height, aim.origin.z) + way * (away.isFinite ? away : 0)
        // the top of the screen is always the top of the board, even looking straight down
        let ahead = eye.rotation.act(upward) - eye.rotation.act(toYou)
        stand.setPosition(to, relativeTo: nil)
        stand.setOrientation(simd_quatf(angle: atan2(-ahead.x, -ahead.z), axis: upward), relativeTo: nil)
        stand.scale = simd_mix(stand.isEnabled ? stand.scale : SIMD3(repeating: 0.7), .one, SIMD3(repeating: 0.15)) // pops in
        stand.isEnabled = true
        if stage != .found { stage = .found }
    }

    // keeps the last bunch of heights. true once they all agree
    private func measure(_ y: Float, real: Bool) -> Bool {
        if real != measured { heights = [] } // don't mix guesses with the real thing
        measured = real
        heights = heights.suffix(39) + [y]
        let sorted = heights.sorted()
        height = sorted[sorted.count / 2]
        return real && heights.count == 40 && sorted.last! - sorted.first! < 0.004
    }

    // if you put it down on a guess, move it once to where the table really is. after that it's locked
    private func settle() {
        let p = stand.position(relativeTo: nil)
        let down = ARRaycastQuery(origin: p + upward * 0.1, direction: -upward, allowing: .existingPlaneGeometry, alignment: .horizontal)
        guard let hit = view.session.raycast(down).first, measure(hit.worldTransform.columns.3.y, real: true), let height else { return }
        stand.setPosition(SIMD3(p.x, p.y + (height - p.y) * 0.08, p.z), relativeTo: nil)
        sure = abs(height - p.y) < 0.001
    }

    func place() -> Bool {
        if stage != .found || !ready || !solid { return false }
        stand.scale = .one
        if !pretend { // pin it to the real world so it doesn't drift
            let pin = ARAnchor(transform: stand.transformMatrix(relativeTo: nil)), old = anchor
            view.session.add(anchor: pin)
            anchor = AnchorEntity(anchor: pin)
            view.scene.addAnchor(anchor)
            stand.transform = .identity
            anchor.addChild(stand)
            view.scene.removeAnchor(old)
        }
        stage = .placed
        return true
    }
    func move() { stage = .found }

    // where a tap lands on the page
    func onPage(_ p: CGPoint) -> CGPoint? {
        guard let ray = view.ray(through: p) else { return nil }
        let from = board.root.convert(position: ray.origin, from: nil), to = board.root.convert(position: ray.origin + ray.direction, from: nil), way = to - from
        let t = (Float(boardTop) - from.y) / way.y
        if t < 0 || !t.isFinite { return nil }
        return CGPoint(x: Double(from.x + way.x * t) + page.width / 2, y: Double(from.z + way.z * t) + page.height / 2)
    }

    private func pretendTable() {
        view.environment.background = .color(UIColor(Color(0xD8CDBB)))
        var wood = PhysicallyBasedMaterial()
        wood.baseColor = .init(tint: UIColor(Color(0x9A6B45)))
        wood.roughness = 0.6
        anchor.addChild(ModelEntity(mesh: .generateBox(size: SIMD3(1.2, 0.04, 0.8), cornerRadius: 0.01), materials: [wood]).at(SIMD3(0, -0.02, 0)))
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 50
        camera.look(at: SIMD3(0, 0, 0.02), from: SIMD3(0, 0.46, 0.42), relativeTo: nil)
        anchor.addChild(camera)
    }
}

struct TableView: View {
    let game: Game, start: () -> Void, onScreen: () -> Void
    @State private var table: Table?
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            if table == nil { note("waking up the camera...") }
            if let table {
                Camera(view: table.view)
                if table.stage == .placed {
                    Color.clear.contentShape(.rect).modifier(Taps(game: game, onPage: table.onPage))
                } else {
                    Color.clear.contentShape(.rect).onTapGesture { if table.place() { start() } }
                }
                if table.stage == .looking { Searching(still: still).allowsHitTesting(false).transition(.opacity) }
                if let hint = hint(table) { note(hint) }
                Group {
                    if table.stage == .placed {
                        Button { table.move() } label: { Tag(text: "move it") }
                    } else if !game.started {
                        Button(action: onScreen) { Tag(text: "play on screen") }
                    }
                }
                .buttonStyle(.plain).padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300)) // let the message show first
            let t = Table(game)
            table = t
            await t.start(still: still)
        }
        .animation(.easeInOut(duration: 0.3), value: table?.stage)
        .onDisappear { table?.stop() }
    }

    private func note(_ text: String) -> some View {
        Note(text: text, size: 24).allowsHitTesting(false).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 48)
    }

    private func hint(_ table: Table) -> String? {
        switch table.stage {
        case .placed: nil
        case .blocked: "the camera's off so i can't see your table. you can turn it on in settings"
        case .looking: table.help
        case .found: !table.ready ? "found it! cutting out the paper..." : !table.solid ? "found it! keep moving a little while i measure..." : game.started ? "tap to put it down" : "found it! tap to put the board down"
        }
    }

    private struct Camera: UIViewRepresentable {
        let view: ARView
        func makeUIView(context: Context) -> ARView { view }
        func updateUIView(_ view: ARView, context: Context) {}
    }
    // a paper ipad looking for a paper table, so you know how to move
    private struct Searching: View {
        let still: Bool
        var body: some View {
            TimelineView(.animation(paused: still)) { time in
                Canvas { ctx, size in
                    let way = still ? 0 : sin(time.date.timeIntervalSinceReferenceDate * 1.7), x = way * 75
                    let c = ctx.moved(size.width / 2, size.height / 2, scale: 1.25)
                    let table = Path(polygon: [CGPoint(x: -92, y: 22), CGPoint(x: 88, y: 20), CGPoint(x: 132, y: 78), CGPoint(x: -134, y: 80)])
                    var legs = Path()
                    for x in [-116.0, 114] { legs.line(x, 80, x * 0.97, 122) }
                    for shape in [legs.outlined(13), table] {
                        c.moved(3, 5).stroke(shape, ink, 12, 0.25)
                        c.stroke(shape, 0xFFF8EA, 12)
                        c.fill(shape, 0x9A6B45)
                    }
                    for row in 0..<3 { // the bits it's looking at light up
                        for col in -4...4 {
                            let spread = 21 + Double(row) * 4.5, px = Double(col) * spread, near = max(0, 1 - abs(px - x) / 62)
                            c.dot(px, 34 + Double(row) * 16, 1.6 + near * 2, 0xF0C56B, 0.3 + near * 0.7)
                        }
                    }
                    let pad = c.moved(x, -64, rotate: way * 7), edge = Path(roundedRect: CGRect(x: -56, y: -40, width: 112, height: 80), cornerRadius: 10, style: .circular)
                    pad.moved(3, 5).stroke(edge, ink, 8, 0.25)
                    pad.stroke(edge, 0xFFF8EA, 8)
                    pad.fill(edge, ink)
                    pad.fill(Path(roundedRect: CGRect(x: -49, y: -33, width: 98, height: 66), cornerRadius: 4, style: .circular), 0xA9C9BD)
                    drawLotus(pad.moved(0, 2, scale: 0.62), .ok, 0, open: false)
                }
            }
            .frame(width: 560, height: 360)
        }
    }
    // a little scrap of paper
    private struct Tag: View {
        let text: String
        var body: some View {
            Text(text).font(.jua(14)).foregroundStyle(Color(0x6B5A4C))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background {
                    Canvas { ctx, size in
                        let scrap = Path(torn: CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4), steps: 5, wonk: 3, seed: 5)
                        ctx.moved(1, 2).fill(scrap, ink, 0.25)
                        ctx.fill(scrap, cream)
                    }
                }
                .rotationEffect(.degrees(-2))
                .padding(12).contentShape(.rect) // easy to hit
        }
    }
    private struct Note: View {
        let text: String, size: Double
        var body: some View {
            Text(text).font(.jua(size)).foregroundStyle(Color(cream))
                .padding(.horizontal, size).padding(.vertical, size * 0.6)
                .background(Color(ink), in: .rect(cornerRadius: size * 0.7, style: .circular))
                .contentShape(.rect)
        }
    }
}
