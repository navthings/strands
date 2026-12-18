import RealityKit
import SwiftUI

@MainActor final class Roller {
    let root = Entity()
    private(set) var rolling = false

    private let scale = 150.0
    private let gravity = 9.8
    private let bounce = PhysicsMaterialResource.generate(friction: 0.7, restitution: 0.25)
    private let shape = Roller.shellShape(scale: 150)
    private var shells: [Entity] = []
    private var landing: [Transform] = []
    private var landed = 0.0

    init() {
        root.position = spot(matX, matY, boardTop + 2)
        root.scale = SIMD3(repeating: Float(scale))
        root.components.set(PhysicsSimulationComponent())

        addWall(size: SIMD3(600, 60, 800), at: SIMD3(0, -30, 0))
        for side: Float in [-1, 1] {
            addWall(size: SIMD3(60, 900, 800), at: SIMD3(side * 91, 450, 0))
            addWall(size: SIMD3(600, 900, 60), at: SIMD3(0, 450, side * 169))
        }
    }

    private func addWall(size: SIMD3<Float>, at position: SIMD3<Float>) {
        let wall = Entity().at(position / Float(scale))
        wall.components.set(CollisionComponent(shapes: [.generateBox(size: size / Float(scale))]))
        wall.components.set(PhysicsBodyComponent(massProperties: .default, material: bounce, mode: .static))
        root.addChild(wall)
    }

    private static func shellShape(scale: Float) -> ShapeResource {
        var points: [SIMD3<Float>] = []
        let outline = svg(Shell.outline).outlined(0.1).cgPath.flattened(threshold: 1)
        outline.applyWithBlock { element in
            if element.pointee.type == .closeSubpath { return }
            let point = element.pointee.points[0]
            for side: Float in [-2.5, 2.5] {
                points.append(SIMD3(Float(point.x * 0.84), side, Float(point.y * 0.84)) / scale)
            }
        }
        return .generateConvex(from: points)
    }

    func position(of i: Int) -> Transform {
        let shell = shells[i]
        let now = Transform(rotation: shell.orientation, translation: shell.position * Float(scale) + root.position)
        if landing.isEmpty { return now }
        let t = Float(smooth(landed))
        return Transform(
            rotation: simd_slerp(now.rotation, landing[i].rotation, t),
            translation: simd_mix(now.translation, landing[i].translation, SIMD3(repeating: t))
        )
    }

    // rolling
    func roll(_ old: [Cowrie], _ new: [Cowrie]) async -> [Cowrie] {
        shells = old.map(makeShell)
        rolling = true
        for i in 0..<6 {
            let changed = new[i].up != old[i].up
            let flips = (changed ? 1.0 : 2) + (Bool.random() ? 2 : 0)
            fling(i, to: CGPoint(x: new[i].x, y: new[i].y), flips: flips, seconds: .random(in: 0.7...0.95))
        }
        await waitUntilStill()
        await flipWrongOnes(new)

        var result = new.indices.map { resting($0, up: new[$0].up) }
        spreadOut(&result)
        await settle(into: result)

        for shell in shells { shell.removeFromParent() }
        shells = []
        landing = []
        landed = 0
        rolling = false
        return result
    }

    private func makeShell(_ cowrie: Cowrie) -> Entity {
        let start = PaperShell.lying(cowrie)
        let shell = Entity()
        shell.position = (start.translation - root.position) / Float(scale)
        shell.orientation = start.rotation
        shell.components.set(CollisionComponent(shapes: [shape]))

        var body = PhysicsBodyComponent(shapes: [shape], mass: 0.1, material: bounce)
        body.isContinuousCollisionDetectionEnabled = true
        body.linearDamping = 0
        body.angularDamping = 0
        shell.components.set(body)
        root.addChild(shell)
        return shell
    }

    private func fling(_ i: Int, to target: CGPoint, flips: Double, seconds: Double) {
        let from = middle(of: i)
        let throwing = SIMD3(
            Float((target.x - from.x) / scale / seconds),
            Float(gravity * seconds / 2),
            Float((target.y - from.y) / scale / seconds)
        )
        let angle = flips * .pi + .random(in: -0.2...0.2)
        let spin = Float((Bool.random() ? angle : -angle) / seconds)
        let axis = shells[i].orientation.act(toYou)
        shells[i].components.set(PhysicsMotionComponent(linearVelocity: throwing, angularVelocity: axis * spin))
    }

    private func flipWrongOnes(_ new: [Cowrie]) async {
        for _ in 0..<3 {
            let wrong = new.indices.filter { isUp($0) != new[$0].up }
            if wrong.isEmpty { return }
            for i in wrong { fling(i, to: middle(of: i), flips: 1, seconds: 0.45) }
            await waitUntilStill()
        }
    }

    private func waitUntilStill() async {
        let started = Date.now
        var stillFrames = 0
        while stillFrames < 8 {
            try? await Task.sleep(for: .milliseconds(16))
            let passed = Date.now.timeIntervalSince(started)
            if passed > 3 { return }
            let still = passed > 0.3 && !shells.contains(where: isMoving)
            stillFrames = still ? stillFrames + 1 : 0
        }
    }

    private func isMoving(_ shell: Entity) -> Bool {
        guard let motion = shell.components[PhysicsMotionComponent.self] else { return false }
        return length(motion.linearVelocity) > 0.06 || length(motion.angularVelocity) > 0.5
    }

    private func middle(of i: Int) -> CGPoint {
        let position = shells[i].position
        return CGPoint(x: matX + Double(position.x) * scale, y: matY + Double(position.z) * scale)
    }

    private func isUp(_ i: Int) -> Bool {
        shells[i].orientation.act(upward).y > 0
    }

    // landing
    private func resting(_ i: Int, up: Bool) -> Cowrie {
        let way = shells[i].orientation.act(toYou)
        let turn = Double(atan2(-way.x, way.z)) * 180 / .pi
        return Cowrie(up: up, x: middle(of: i).x, y: middle(of: i).y, turn: turn)
    }

    private func spreadOut(_ cowries: inout [Cowrie]) {
        for _ in 0..<20 {
            for i in cowries.indices {
                for j in 0..<i {
                    let dx = cowries[i].x - cowries[j].x
                    let dy = cowries[i].y - cowries[j].y
                    let away = max(hypot(dx, dy), 0.1)
                    let push = max(0, 50 - away) / 2
                    cowries[i].x += dx / away * push
                    cowries[i].y += dy / away * push
                    cowries[j].x -= dx / away * push
                    cowries[j].y -= dy / away * push
                }
                cowries[i].x = min(max(cowries[i].x, matX - 38), matX + 38)
                cowries[i].y = min(max(cowries[i].y, matY - 112), matY + 112)
            }
        }
    }

    private func settle(into result: [Cowrie]) async {
        for shell in shells { shell.components.remove(PhysicsBodyComponent.self) }
        landing = result.map(PaperShell.lying)
        let started = Date.now
        while landed < 1 {
            landed = clamp(Date.now.timeIntervalSince(started) / 0.22)
            try? await Task.sleep(for: .milliseconds(8))
        }
    }
}
