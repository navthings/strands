import ARKit
import AVFoundation
import Combine
import RealityKit
import SwiftUI

#if targetEnvironment(simulator)
let pretend = true
#else
let pretend = false
#endif

let canTable = pretend || ARWorldTrackingConfiguration.isSupported

@MainActor @Observable final class Table {
    enum Stage {
        case looking, found, placed, blocked
    }

    private(set) var stage = Stage.looking
    private(set) var ready = false

    @ObservationIgnored let view = ARView(frame: .zero, cameraMode: pretend ? .nonAR : .ar, automaticallyConfigureSession: false)
    @ObservationIgnored private let game: Game
    @ObservationIgnored private let board: PaperBoard
    @ObservationIgnored private let stand = Entity()
    @ObservationIgnored private var anchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private var still = false

    @ObservationIgnored private let finder = DeskFinder()
    @ObservationIgnored private var finding = false
    @ObservationIgnored private var lastPhoto = 0.0
    @ObservationIgnored private var deskHeight: Float?
    @ObservationIgnored private var boardHeight: Float = 0

    private var middle: CGPoint {
        CGPoint(x: view.bounds.midX, y: view.bounds.midY)
    }

    init(_ game: Game) {
        self.game = game
        board = PaperBoard(game)
        stand.addChild(board.root)
        stand.isEnabled = false
        anchor.addChild(stand)
        view.scene.addAnchor(anchor)
        addLights()
        if pretend { addPretendTable() }
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.update() }
    }

    func start(still: Bool) async {
        self.still = still
        if pretend {
            deskHeight = 0
        } else {
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                stage = .blocked
                return
            }
            let configuration = ARWorldTrackingConfiguration()
            configuration.planeDetection = .horizontal
            view.session.run(configuration)
        }
        await board.build()
        ready = true
    }

    func stop() {
        updates = nil
        if !pretend { view.session.pause() }
    }

    private func update() {
        if stage == .looking || stage == .found {
            if !pretend { findDesk() }
            if let deskHeight { followCamera(to: deskHeight) }
        }
        game.tick(.now)
        let time = still ? 0 : Date.now.timeIntervalSinceReferenceDate
        let facing = stand.orientation(relativeTo: nil).inverse * view.cameraTransform.rotation
        board.update(time, facing: facing)
    }

    // finding
    private func findDesk() {
        guard !finding, let frame = view.session.currentFrame, case .normal = frame.camera.trackingState else { return }
        if frame.timestamp - lastPhoto < 0.1 { return }
        guard let photo = Photo(frame) else { return }
        lastPhoto = frame.timestamp
        finding = true
        Task {
            if let height = await finder.look(at: photo) ?? planeHeight() { deskHeight = height }
            finding = false
        }
    }

    private func planeHeight() -> Float? {
        let hits = view.raycast(from: middle, allowing: .existingPlaneGeometry, alignment: .horizontal)
        let table = hits.first { ($0.anchor as? ARPlaneAnchor)?.classification != .floor }
        return table?.worldTransform.columns.3.y
    }

    private func followCamera(to height: Float) {
        guard let ray = view.ray(through: middle) else { return }
        if stage == .looking {
            stage = .found
            boardHeight = height
            stand.scale = SIMD3(repeating: 0.7)
            stand.isEnabled = true
        }
        boardHeight += (height - boardHeight) * 0.15
        stand.scale += (SIMD3(repeating: 1) - stand.scale) * 0.15

        let camera = view.cameraTransform.rotation
        let ahead = camera.act(upward) - camera.act(toYou)
        stand.setPosition(pointOnDesk(ray), relativeTo: nil)
        stand.setOrientation(simd_quatf(angle: atan2(-ahead.x, -ahead.z), axis: upward), relativeTo: nil)
    }

    private func pointOnDesk(_ ray: (origin: SIMD3<Float>, direction: SIMD3<Float>)) -> SIMD3<Float> {
        let farthest: Float = 1.5
        let under = SIMD3(ray.origin.x, boardHeight, ray.origin.z)
        let flat = SIMD3(ray.direction.x, 0, ray.direction.z)
        if length(flat) < 0.001 { return under }

        let drop = boardHeight - ray.origin.y
        let hitsDesk = ray.direction.y < -0.01 && drop < 0
        let away = hitsDesk ? length(flat) * drop / ray.direction.y : farthest
        return under + normalize(flat) * min(away, farthest)
    }

    // placing
    func place() -> Bool {
        if stage != .found || !ready { return false }
        stand.scale = .one
        if !pretend { pinToWorld() }
        stage = .placed
        return true
    }

    func move() {
        stage = .found
    }

    private func pinToWorld() {
        let pin = ARAnchor(transform: stand.transformMatrix(relativeTo: nil))
        let old = anchor
        view.session.add(anchor: pin)
        anchor = AnchorEntity(anchor: pin)
        view.scene.addAnchor(anchor)
        stand.transform = .identity
        anchor.addChild(stand)
        view.scene.removeAnchor(old)
    }

    func toPage(_ touch: CGPoint) -> CGPoint? {
        guard let ray = view.ray(through: touch) else { return nil }
        let from = board.root.convert(position: ray.origin, from: nil)
        let to = board.root.convert(position: ray.origin + ray.direction, from: nil)
        let way = to - from
        let t = (Float(boardTop) - from.y) / way.y
        if t < 0 || !t.isFinite { return nil }
        let hit = from + way * t
        return CGPoint(x: Double(hit.x) + page.width / 2, y: Double(hit.z) + page.height / 2)
    }

    // scene
    private func addLights() {
        let sun = DirectionalLight()
        sun.light.intensity = 1900
        sun.shadow = .init(shadowProjection: .fixed(zNear: 0.3, zFar: 2, orthographicScale: 0.56), depthBias: 0.8)
        stand.addChild(sun)
        sun.look(at: .zero, from: SIMD3(-0.7, 1, -0.45), relativeTo: stand)

        let sky = LinearGradient(colors: [.white, Color(0xF4EEE4), Color(0xB9AA98)], startPoint: .top, endPoint: .bottom)
        if let image = ImageRenderer(content: sky.frame(width: 512, height: 256)).cgImage {
            view.environment.lighting.resource = try? EnvironmentResource(equirectangular: image)
        }
        view.environment.lighting.intensityExponent = -0.3
        view.renderOptions = [.disableMotionBlur, .disableDepthOfField, .disableGroundingShadows, .disableAREnvironmentLighting]
    }

    private func addPretendTable() {
        view.environment.background = .color(UIColor(Color(0xD8CDBB)))
        var wood = PhysicallyBasedMaterial()
        wood.baseColor = .init(tint: UIColor(Color(0x9A6B45)))
        wood.roughness = 0.6
        let top = ModelEntity(mesh: .generateBox(size: SIMD3(1.2, 0.04, 0.8), cornerRadius: 0.01), materials: [wood])
        anchor.addChild(top.at(SIMD3(0, -0.02, 0)))

        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 50
        camera.look(at: SIMD3(0, 0, 0.02), from: SIMD3(0, 0.46, 0.42), relativeTo: nil)
        anchor.addChild(camera)
    }
}

// camera
private extension Photo {
    init?(_ frame: ARFrame) {
        let image = frame.capturedImage
        CVPixelBufferLockBaseAddress(image, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        guard let start = CVPixelBufferGetBaseAddressOfPlane(image, 0) else { return nil }
        let bytes = start.assumingMemoryBound(to: UInt8.self)
        let rowLength = CVPixelBufferGetBytesPerRowOfPlane(image, 0)
        let blockX = CVPixelBufferGetWidthOfPlane(image, 0) / Photo.width
        let blockY = CVPixelBufferGetHeightOfPlane(image, 0) / Photo.height

        func average(_ x: Int, _ y: Int) -> Float {
            var sum = 0
            var count = 0
            for row in stride(from: y * blockY, to: (y + 1) * blockY, by: 2) {
                for column in stride(from: x * blockX, to: (x + 1) * blockX, by: 2) {
                    sum += Int(bytes[row * rowLength + column])
                    count += 1
                }
            }
            return Float(sum) / Float(count)
        }

        var pixels: [Float] = []
        for y in 0..<Photo.height {
            for x in 0..<Photo.width { pixels.append(average(x, y)) }
        }
        let lens = frame.camera.intrinsics
        self.init(
            pixels: pixels,
            time: frame.timestamp,
            camera: frame.camera.transform,
            focal: SIMD2(lens[0][0] / Float(blockX), lens[1][1] / Float(blockY)),
            center: SIMD2(lens[2][0] / Float(blockX) - 0.5, lens[2][1] / Float(blockY) - 0.5)
        )
    }
}
