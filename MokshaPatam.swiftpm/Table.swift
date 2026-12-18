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
    let root = Entity(), size: Float = 0.0007 // how big one step of the page is, in meters
    private let game: Game, roller = Roller()
    private var tiles: [Entity] = [], ladderPapers: [PaperLadder] = [], snakePapers: [PaperSnake] = [], shells: [PaperShell] = []
    private let lotus = PaperLotus(), bubble = PaperBubble(), tip = PaperBubble(), mat = paperMat()
    private let ladderBox = Entity(), snakeBox = Entity(), shellBox = Entity()
    private var puffs: [Int: Entity] = [:], puffPapers: [String: Entity] = [:], shown = [Tile?](repeating: nil, count: 72)

    init(_ game: Game) {
        self.game = game
        root.scale = SIMD3(repeating: size)
        [paperSheets(), mat, ladderBox, snakeBox, shellBox, roller.root, lotus.root, bubble.root, tip.root].forEach { root.addChild($0) }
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
            let tile = paperTile(n, print)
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
        root.position = SIMD3(Float(game.shake.x), 0, Float(game.shake.y)) * size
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
    @ObservationIgnored let view = ARView(frame: .zero, cameraMode: pretend ? .nonAR : .ar, automaticallyConfigureSession: false)
    private let game: Game, board: PaperBoard
    private let stand = Entity() // the board, its light and its shadow
    @ObservationIgnored private var anchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private var still = false

    init(_ game: Game) {
        self.game = game
        board = PaperBoard(game)
        stand.addChild(board.root)
        let sun = DirectionalLight()
        sun.light.intensity = 1900
        sun.shadow = .init(shadowProjection: .fixed(zNear: 0.3, zFar: 2, orthographicScale: 0.65), depthBias: 0.8)
        stand.addChild(sun)
        sun.look(at: .zero, from: SIMD3(-0.7, 1, -0.45), relativeTo: stand)
        // clear, but shadows still land on it
        if !pretend { stand.addChild(ModelEntity(mesh: .generatePlane(width: 1.4, depth: 1.4), materials: [OcclusionMaterial(receivesDynamicLighting: true)])) }
        stand.isEnabled = false
        anchor.addChild(stand)
        view.scene.addAnchor(anchor)
        view.renderOptions = [.disableMotionBlur, .disableDepthOfField]
        view.environment.lighting.intensityExponent = pretend ? -1.8 : -0.5
        if pretend { pretendTable() }
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.frame() }
    }

    func start(still: Bool) async {
        self.still = still
        if !pretend {
            guard await AVCaptureDevice.requestAccess(for: .video) else { stage = .blocked; return }
            let look = ARWorldTrackingConfiguration()
            look.planeDetection = .horizontal
            look.environmentTexturing = .automatic
            view.session.run(look)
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
        game.tick(.now)
        board.update(still ? 0 : Date.now.timeIntervalSinceReferenceDate, facing: stand.orientation(relativeTo: nil).inverse * view.cameraTransform.rotation)
    }

    // before you put it down, the board slides along wherever you point
    private func follow() {
        var to = SIMD3<Float>.zero, facing = turn(0, upward)
        if !pretend {
            let eye = view.cameraTransform.translation
            guard let hit = view.raycast(from: CGPoint(x: view.bounds.midX, y: view.bounds.midY), allowing: .estimatedPlane, alignment: .horizontal).first else { return }
            let p = hit.worldTransform.columns.3
            to = SIMD3(p.x, p.y, p.z)
            if distance(to, eye) > 2.5 { return }
            facing = simd_quatf(angle: atan2(eye.x - to.x, eye.z - to.z), axis: upward)
        }
        let first = stage == .looking && !stand.isEnabled
        stand.setPosition(first ? to : simd_mix(stand.position(relativeTo: nil), to, SIMD3(repeating: 0.2)), relativeTo: nil)
        stand.setOrientation(first ? facing : simd_slerp(stand.orientation(relativeTo: nil), facing, 0.2), relativeTo: nil)
        stand.isEnabled = true
        if stage != .found { stage = .found }
    }

    func place() -> Bool {
        if stage != .found || !ready { return false }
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
            if let table {
                Camera(view: table.view)
                if table.stage == .placed {
                    Color.clear.contentShape(.rect).modifier(Taps(game: game, onPage: table.onPage))
                } else {
                    Color.clear.contentShape(.rect).onTapGesture { if table.place() { start() } }
                }
                if let hint = hint(table) { Note(text: hint, size: 24).allowsHitTesting(false).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 48) }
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
            let t = Table(game)
            table = t
            await t.start(still: still)
        }
        .onDisappear { table?.stop() }
    }

    private func hint(_ table: Table) -> String? {
        switch table.stage {
        case .placed: nil
        case .blocked: "the camera's off so i can't see your table. you can turn it on in settings"
        case .looking: "point me at a table and move around a bit"
        case .found: table.ready ? "tap to put the board down" : "cutting out the paper..."
        }
    }

    private struct Camera: UIViewRepresentable {
        let view: ARView
        func makeUIView(context: Context) -> ARView { view }
        func updateUIView(_ view: ARView, context: Context) {}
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
