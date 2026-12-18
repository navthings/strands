import SwiftUI

extension Path {
    mutating func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        move(to: CGPoint(x: x1, y: y1))
        addLine(to: CGPoint(x: x2, y: y2))
    }

    init(polygon points: [CGPoint]) {
        self.init()
        addLines(points)
        closeSubpath()
    }

    init(dot radius: Double, x: Double = 0, y: Double = 0) {
        self.init(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    init(box: CGRect, corner: Double) {
        self.init(roundedRect: box, cornerRadius: corner, style: .circular)
    }

    init(rounded points: [CGPoint]) {
        self.init()
        move(to: mix(points[0], points[1], 0.5))
        for i in 1...points.count {
            let point = points[i % points.count]
            let next = points[(i + 1) % points.count]
            addQuadCurve(to: mix(point, next, 0.5), control: point)
        }
        closeSubpath()
    }

    // torn
    init(torn box: CGRect, steps: Int, wonk: Double, _ seedX: (Int, Int) -> Double, _ seedY: (Int, Int) -> Double) {
        let corners = [
            CGPoint(x: box.minX, y: box.minY),
            CGPoint(x: box.maxX, y: box.minY),
            CGPoint(x: box.maxX, y: box.maxY),
            CGPoint(x: box.minX, y: box.maxY),
        ]
        var points: [CGPoint] = []
        for side in 0..<4 {
            for step in 0..<steps {
                var point = mix(corners[side], corners[(side + 1) % 4], Double(step) / Double(steps))
                point.x += (noise(seedX(side, step)) - 0.5) * wonk
                point.y += (noise(seedY(side, step)) - 0.5) * wonk
                points.append(point)
            }
        }
        self.init(polygon: points)
    }

    init(torn box: CGRect, steps: Int, wonk: Double, seed: Double) {
        self.init(torn: box, steps: steps, wonk: wonk) { side, step in
            seed + Double(side * 31 + step)
        } _: { side, step in
            seed + Double(side * 37 + step + 90)
        }
    }

    func moved(_ x: Double, _ y: Double, scale: Double = 1) -> Path {
        applying(CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: scale))
    }

    func outlined(_ width: Double) -> Path {
        strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func fatter(_ width: Double) -> Path {
        union(outlined(width))
    }
}

extension GraphicsContext {
    func moved(_ x: Double, _ y: Double, rotate: Double = 0, scale wide: Double = 1, _ tall: Double? = nil) -> GraphicsContext {
        var copy = self
        copy.translateBy(x: x, y: y)
        if rotate != 0 { copy.rotate(by: .degrees(rotate)) }
        if wide != 1 || tall != nil { copy.scaleBy(x: wide, y: tall ?? wide) }
        return copy
    }

    func scaled(_ wide: Double, _ tall: Double, around x: Double, _ y: Double, drop: Double = 0) -> GraphicsContext {
        moved(x, y + drop, scale: wide, tall).moved(-x, -y)
    }

    func faded(_ opacity: Double) -> GraphicsContext {
        var copy = self
        copy.opacity *= opacity
        return copy
    }

    func fill(_ path: Path, _ color: Hex, _ opacity: Double = 1) {
        fill(path, with: .color(Color(color).opacity(opacity)))
    }

    @MainActor func fill(_ shape: String, _ color: Hex, _ opacity: Double = 1) {
        fill(svg(shape), color, opacity)
    }

    func stroke(_ path: Path, _ color: Hex, _ width: Double, _ opacity: Double = 1) {
        let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        stroke(path, with: .color(Color(color).opacity(opacity)), style: style)
    }

    @MainActor func stroke(_ shape: String, _ color: Hex, _ width: Double) {
        stroke(svg(shape), color, width)
    }

    func dot(_ x: Double, _ y: Double, _ radius: Double, _ color: Hex, _ opacity: Double = 1) {
        fill(Path(dot: radius, x: x, y: y), color, opacity)
    }

    func text(_ string: String, _ x: Double, _ y: Double, _ size: Double, _ color: Hex, _ opacity: Double = 1, centered: Bool = false) {
        let text = resolve(Text(string).font(.jua(size)).foregroundStyle(Color(color).opacity(opacity)))
        let box = text.measure(in: CGSize(width: 9999, height: 999))
        let left = centered ? x - box.width / 2 : x
        draw(text, at: CGPoint(x: left, y: y - text.firstBaseline(in: box)), anchor: .topLeading)
    }
}

// font
extension Font {
    static func jua(_ size: Double) -> Font {
        .custom("Jua-Regular", fixedSize: size)
    }
}

func textWidth(_ text: String, _ size: Double) -> Double {
    let font = UIFont(name: "Jua-Regular", size: size) ?? .systemFont(ofSize: size)
    return (text as NSString).size(withAttributes: [.font: font]).width
}
