import RealityKit
import SwiftUI

let sheet = 1.2
let gap = 3.2
let squareHeight = 8.0
let boardTop = squareHeight + sheet

let across = SIMD3<Float>(1, 0, 0)
let upward = SIMD3<Float>(0, 1, 0)
let toYou = SIMD3<Float>(0, 0, 1)

func spot(_ x: Double, _ y: Double, _ height: Double = 0) -> SIMD3<Float> {
    SIMD3(Float(x - page.width / 2), Float(height), Float(y - page.height / 2))
}

func spot(_ point: CGPoint, _ height: Double = 0) -> SIMD3<Float> {
    spot(point.x, point.y, height)
}

func turn(_ degrees: Double, _ axis: SIMD3<Float>) -> simd_quatf {
    simd_quatf(angle: Float(degrees * .pi / 180), axis: axis)
}

// entities
extension Entity {
    convenience init(_ children: [Entity]) {
        self.init()
        for child in children { addChild(child) }
    }

    func at(_ position: SIMD3<Float>) -> Self {
        self.position = position
        return self
    }

    func up(_ height: Double) -> Self {
        at(SIMD3(0, Float(height), 0))
    }

    func withoutShadow() -> Self {
        components.set(DynamicLightShadowComponent(castsShadow: false))
        for child in children { _ = child.withoutShadow() }
        return self
    }

    func fade(to opacity: Double) {
        isEnabled = opacity > 0.01
        if opacity < 1 {
            components.set(OpacityComponent(opacity: Float(opacity)))
        } else {
            components.remove(OpacityComponent.self)
        }
    }
}

// materials
@MainActor private var materials: [Hex: PhysicallyBasedMaterial] = [:]

@MainActor func paperColor(_ color: Hex) -> PhysicallyBasedMaterial {
    if let material = materials[color] { return material }
    var material = PhysicallyBasedMaterial()
    material.baseColor = .init(tint: UIColor(Color(color)))
    material.roughness = 1.0
    material.specular = 0.1
    material.faceCulling = .none
    materials[color] = material
    return material
}

@MainActor struct Print {
    let material: PhysicallyBasedMaterial
    let area: CGRect

    init(_ image: UIImage?, _ area: CGRect) {
        var material = paperColor(paper)
        if let image = image?.cgImage, let texture = try? TextureResource(image: image, options: .init(semantic: .color)) {
            material.baseColor = .init(tint: .white, texture: .init(texture))
        }
        self.material = material
        self.area = area
    }

    init(_ area: CGRect, on color: Hex, scale: Double = 8, _ draw: @escaping @MainActor (GraphicsContext) -> Void) {
        let canvas = Canvas { ctx, _ in draw(ctx.moved(-area.minX, -area.minY)) }
        let renderer = ImageRenderer(content: canvas.frame(width: area.width, height: area.height).background(Color(color)))
        renderer.scale = scale
        self.init(renderer.uiImage, area)
    }
}

// cutting
private enum Side: Int, CaseIterable {
    case top, edge, back
}

private struct CutMesh {
    var positions: [SIMD3<Float>] = []
    var normals: [SIMD3<Float>] = []
    var textures: [SIMD2<Float>] = []
    var triangles: [UInt32] = []
}

private let oversize = 20.0

private var cutOptions: MeshResource.ShapeExtrusionOptions {
    let softness = 0.22
    var options = MeshResource.ShapeExtrusionOptions()
    options.extrusionMethod = .linear(depth: Float((sheet - softness * 2) * oversize))
    options.boundaryResolution = .uniformSegmentsPerSpan(segmentCount: 6)
    options.chamferRadius = Float(softness * oversize)
    options.chamferResolution = .uniformSegmentsPerSpan(segmentCount: 2)
    options.materialAssignment = .init(front: 0, back: 2, extrusion: 1, frontChamfer: 1, backChamfer: 1)
    return options
}

@MainActor func cut(_ shape: Path, _ color: Hex, standing: Bool = false, print: Print? = nil, back: Print? = nil) -> Entity {
    var meshes = [CutMesh](repeating: CutMesh(), count: Side.allCases.count)
    let bigShape = shape.applying(CGAffineTransform(scaleX: oversize, y: -oversize))

    for piece in bigShape.cgPath.componentsSeparated() {
        guard let mesh = try? MeshResource(extruding: Path(piece), extrusionOptions: cutOptions) else { continue }
        let bottom = mesh.bounds.min.z
        for part in mesh.contents.models.flatMap(\.parts) {
            let side = Side(rawValue: part.materialIndex)!
            if side == .back, back == nil { continue }
            let area = side == .back ? back?.area : print?.area
            meshes[side.rawValue].add(part, bottom: bottom, side: side, area: area, standing: standing)
        }
    }

    let descriptors = Side.allCases.compactMap { meshes[$0.rawValue].descriptor(for: $0) }
    guard let mesh = try? MeshResource.generate(from: descriptors) else { return Entity() }
    let top = print?.material ?? paperColor(color)
    let edge = paperColor(blend(color, with: 0xFAFAFA, 0.2))
    return ModelEntity(mesh: mesh, materials: [top, edge] + (back.map { [$0.material] } ?? []))
}

private extension CutMesh {
    mutating func add(_ part: MeshResource.Part, bottom: Float, side: Side, area: CGRect?, standing: Bool) {
        let first = UInt32(positions.count)
        triangles += part.triangleIndices?.elements.map { $0 + first } ?? []

        for (position, normal) in zip(part.positions.elements, part.normals?.elements ?? []) {
            let point = SIMD3(position.x, position.y, position.z - bottom) / Float(oversize)
            let facing = side == .back ? -normal : normal
            positions.append(standing ? point : layFlat(point))
            normals.append(standing ? facing : layFlat(facing))
            textures.append(texture(at: point, in: area ?? CGRect(x: 0, y: 0, width: 1, height: 1)))
        }
    }

    private func layFlat(_ v: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(v.x, v.z, -v.y)
    }

    private func texture(at point: SIMD3<Float>, in area: CGRect) -> SIMD2<Float> {
        let x = (Double(point.x) - area.minX) / area.width
        let y = (-Double(point.y) - area.minY) / area.height
        return SIMD2(Float(x), Float(1 - y))
    }

    func descriptor(for side: Side) -> MeshDescriptor? {
        if positions.isEmpty { return nil }
        var descriptor = MeshDescriptor()
        descriptor.positions = .init(positions)
        descriptor.normals = .init(normals)
        descriptor.textureCoordinates = .init(textures)
        descriptor.primitives = .triangles(triangles)
        descriptor.materials = .allFaces(UInt32(side.rawValue))
        return descriptor
    }
}

// letters
extension Path {
    init(letter: Character, size: Double) {
        self.init()
        let font = CTFontCreateWithName("Jua-Regular" as CFString, size, nil)
        var letters = Array(String(letter).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: letters.count)
        CTFontGetGlyphsForCharacters(font, &letters, &glyphs, letters.count)
        let width = CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, nil, 1)
        if let shape = CTFontCreatePathForGlyph(font, glyphs[0], nil) {
            addPath(Path(shape), transform: CGAffineTransform(translationX: -width / 2, y: 0).scaledBy(x: 1, y: -1))
        }
    }
}
