import Combine
import RealityKit
import SwiftUI

// the whole board in paper. it just copies what the game is doing every frame
@MainActor final class PaperBoard {
    let root = Entity()
    private let game: Game
    private let tiles: [Entity], ladderPapers = feet.map { PaperLadder($0) }, snakePapers = heads.map { PaperSnake($0) }, shells = (0..<6).map { _ in PaperShell() }
    private let lotus = PaperLotus(), bubble = PaperBubble(), tip = PaperBubble(), mat = paperMat()
    private let ladderBox: Entity, snakeBox: Entity, shellBox: Entity
    private var puffs: [Int: Entity] = [:]

    init(_ game: Game) {
        self.game = game
        let print = Print(game.printSquares(4), CGRect(origin: .zero, size: page))
        tiles = (1...72).map { paperTile($0, print) }
        ladderBox = Entity(ladderPapers.map(\.root))
        snakeBox = Entity(snakePapers.map(\.root))
        shellBox = Entity(shells.map(\.root))
        ([paperSheets(), mat, ladderBox, snakeBox, shellBox, lotus.root, bubble.root, tip.root] + tiles).forEach { root.addChild($0) }
    }

    // facing: which way a card has to point to face you
    func update(_ time: Double, facing: simd_quatf) {
        for (i, paper) in tiles.enumerated() {
            let t = game.tiles[i], p = at(i + 1)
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
        for (shell, c) in zip(shells, game.cowries) { shell.update(c) }
        lotus.update(game, time)
        if let b = game.bubble {
            bubble.show(b.text, spot(b.at.x, b.at.y - 26, boardTop + 12), size: b.size, opacity: b.opacity, facing: facing)
        } else { bubble.root.isEnabled = false }
        if let n = game.tip {
            tip.show("\(n) · \(name(n))", spot(at(n).x, at(n).y, boardTop + 14), size: 0.8, opacity: game.tipOpacity, facing: facing)
        }
        for (id, dot) in puffs where game.puffs[id] == nil { dot.removeFromParent(); puffs[id] = nil }
        for (id, p) in game.puffs {
            let dot = puffs[id] ?? cut(Path(dot: p.r), p.color), e = easeOut(p.t)
            if puffs[id] == nil { puffs[id] = dot; root.addChild(dot) }
            dot.position = spot(p.x + cos(p.angle) * 30 * e, p.y - 18 + sin(p.angle) * 30 * e, boardTop + 3 + 12 * sin(p.t * .pi))
            dot.scale = SIMD3(repeating: Float(mix(1, 0.3, e)))
            dot.fade = 1 - e
        }
    }
}

struct TableView: UIViewRepresentable {
    let game: Game

    @MainActor final class Runner {
        var board: PaperBoard?, updates: (any Cancellable)?
    }
    func makeCoordinator() -> Runner { Runner() }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false), runner = context.coordinator
        let board = PaperBoard(game), world = AnchorEntity(world: .zero)
        board.root.scale = SIMD3(repeating: 0.0007)
        world.addChild(board.root)

        let sun = DirectionalLight()
        sun.light.intensity = 1900
        sun.shadow = .init(shadowProjection: .fixed(zNear: 0.3, zFar: 2, orthographicScale: 0.65), depthBias: 0.8)
        sun.look(at: .zero, from: SIMD3(-0.7, 1, -0.45), relativeTo: nil)
        world.addChild(sun)

        // a pretend table and camera, for the simulator
        view.environment.background = .color(UIColor(Color(0xD8CDBB)))
        var wood = PhysicallyBasedMaterial()
        wood.baseColor = .init(tint: UIColor(Color(0x9A6B45)))
        wood.roughness = 0.6
        world.addChild(ModelEntity(mesh: .generateBox(size: SIMD3(1.2, 0.04, 0.8), cornerRadius: 0.01), materials: [wood]).at(SIMD3(0, -0.02, 0)))
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 50
        camera.look(at: SIMD3(0, 0, 0.02), from: SIMD3(0, 0.46, 0.42), relativeTo: nil)
        let zoom = UserDefaults.standard.integer(forKey: "zoom")
        if zoom > 0 {
            let p = spot(at(zoom).x, at(zoom).y, 20) * 0.0007
            camera.look(at: p, from: p + SIMD3(0, 0.12, 0.15), relativeTo: nil)
        }
        view.environment.lighting.intensityExponent = -1.8
        world.addChild(camera)

        view.scene.addAnchor(world)
        runner.board = board
        runner.updates = view.scene.subscribe(to: SceneEvents.Update.self) { [game, unowned view] _ in
            game.tick(.now)
            board.update(Date.now.timeIntervalSinceReferenceDate, facing: board.root.orientation(relativeTo: nil).inverse * view.cameraTransform.rotation)
        }
        return view
    }
    func updateUIView(_ view: ARView, context: Context) {}
}
