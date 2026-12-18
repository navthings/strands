import SwiftUI

// colours
let ink: UInt32 = 0x2E211B, cream: UInt32 = 0xEAE0C7, paper: UInt32 = 0xF5F0E3, orange: UInt32 = 0xC06225, faded: UInt32 = 0xB0A282
let rowColors: [UInt32] = [0xC77B60, 0xD99A62, 0xE4BC6C, 0xB3B57E, 0x86ADA2, 0x86A5BF, 0xA49BC4, 0xD0A3B5]
let rowInks: [UInt32] = [0x8E4530, 0x9C5A22, 0x94690F, 0x66692F, 0x3B6B5F, 0x3F6384, 0x5E5490, 0x8D5670]
let skins: [(UInt32, UInt32)] = [(0xB23F2C, 0xF2C79B), (0x2F4B6E, 0xEDBE55), (0x5F3B6C, 0xEBA08F), (0x1F5F66, 0xF1DDAA), (0x8C2F4D, 0xF4BCA9)]

extension Color {
    init(_ hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

// the lighter half of the checkerboard
func tint(_ hex: UInt32) -> UInt32 {
    func part(_ shift: UInt32, _ to: Double) -> UInt32 { UInt32(mix(Double(hex >> shift & 255), to, 0.58).rounded()) << shift }
    return part(16, 250) | part(8, 244) | part(0, 230)
}

// maths
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func smooth(_ q: Double) -> Double { q * q * (3 - 2 * q) }
func easeOut(_ q: Double) -> Double { 1 - pow(1 - q, 3) }
// goes a bit past the end then settles
func pop(_ q: Double) -> Double { 1 + 2.4 * pow(q - 1, 3) + 1.4 * pow(q - 1, 2) }
// same wonky edges every time
func rnd(_ s: Double) -> Double { let x = sin(s * 127.1 + 3.7) * 43758.5; return x - floor(x) }

// the lotus
enum Lotus {
    static let leafL = "M-2 19C-9 10 -21 11 -26 18C-17 24 -8 23 -2 19Z", leafR = "M2 19C9 10 21 11 26 18C17 24 8 23 2 19Z"
    static let middle = "M0 -33C10 -23 13 -6 10 6C7 14 3 17 0 17C-3 17 -7 14 -10 6C-13 -6 -10 -23 0 -33Z"
    static let left = "M0 17C-12 16 -20 6 -19 -10C-10 -7 -3 2 0 17Z", right = "M0 17C12 16 20 6 19 -10C10 -7 3 2 0 17Z"
    static let shine = "M0 -27C4 -19 6 -8 5 2"
    static let petal = "M0 6C-9 -4 -8 -22 0 -30C8 -22 9 -4 0 6Z"
}

// the cowries
enum Shell {
    static let outline = "M0 -31C10 -31 22 -17 21 2C20 18 10 31 1 31C-9 31 -21 19 -21 1C-21 -17 -10 -31 0 -31Z"
    static let shade = "M-15 -14C-19 0 -15 17 -6 25C-11 12 -12 -4 -8 -22C-11 -21 -13 -18 -15 -14Z"
    static let mouth = "M-1 -25C7 -14 9 10 2 25C-7 12 -9 -12 -1 -25Z"
    static let back = "M0 -22C8 -22 14 -11 14 2C14 13 7 22 1 22C-7 22 -14 13 -14 1C-14 -11 -7 -22 0 -22Z"
    static let shine = "M-16 -9C-14 -17 -10 -22 -6 -25"
    static let spots = [(-5.0, -9.0, 3.0), (5, -3, 2.4), (-4, 4, 2.2), (4, 11, 2.8), (4, -14, 1.8), (-5, 14, 1.7)]
    static let teeth: Path = {
        var p = Path()
        for i in 0..<9 {
            let y = -18 + Double(i) * 4.5, w = 6.5 * sin(Double(i + 1) / 10 * .pi) + 2
            p.line(-w - 2.5 + y * 0.08, y, -w + 2 + y * 0.08, y)
            p.line(w + 2.5 + y * 0.08, y, w - 2 + y * 0.08, y)
        }
        return p
    }()
}

let appleLogo = "M788.1 340.9c-5.8 4.5-108.2 62.2-108.2 190.5 0 148.4 130.3 200.9 134.2 202.2-.6 3.2-20.7 71.9-68.7 141.9-42.8 61.6-87.5 123.1-155.5 123.1s-85.5-39.5-164-39.5c-76.5 0-103.7 40.8-165.9 40.8s-105.6-57-155.5-127C46.7 790.7 0 663 0 541.8c0-194.4 126.4-297.5 250.8-297.5 66.1 0 121.2 43.4 162.7 43.4 39.5 0 101.1-46 176.3-46 28.5 0 130.9 2.6 198.3 99.2zm-234-181.5c31.1-36.9 53.1-88.1 53.1-139.3 0-7.1-.6-14.3-1.9-20.1-50.6 1.9-110.8 33.7-147.1 75.8-28.5 32.4-55.1 83.6-55.1 135.5 0 7.8 1.3 15.6 1.9 18.1 3.2.6 8.4 1.3 13.6 1.3 45.4 0 102.5-30.4 135.5-71.3z"
let nextArrow = "M4.66215 0C-1.44709 0.403369 -0.266408 5.88222 1.08759 8.57122C3.74143 11.5964 9.79652 18.2853 12.7861 20.8399C15.7758 23.3945 18.7979 21.9043 19.9353 20.8399C22.4266 17.9828 28.0593 11.5292 30.6589 8.57122C34.0385 1.84864 29.9007 0.0560002 27.4093 0C19.2853 1.84868 11.1614 1.84868 4.66215 0Z"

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

    // a paper rectangle with wonky torn edges
    init(torn r: CGRect, steps: Int, wonk: Double, _ jx: (Int, Int) -> Double, _ jy: (Int, Int) -> Double) {
        let c = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        var points: [CGPoint] = []
        for s in 0..<4 {
            for k in 0..<steps {
                let a = c[s], b = c[(s + 1) % 4], t = Double(k) / Double(steps)
                points.append(CGPoint(x: mix(a.x, b.x, t) + (rnd(jx(s, k)) - 0.5) * wonk, y: mix(a.y, b.y, t) + (rnd(jy(s, k)) - 0.5) * wonk))
            }
        }
        self.init(polygon: points)
    }
}

// reads svg paths so i can reuse the ones from the web version
@MainActor private var parsed: [String: Path] = [:]
@MainActor func svg(_ d: String) -> Path {
    if let p = parsed[d] { return p }
    let p = parse(d)
    parsed[d] = p
    return p
}

private func parse(_ d: String) -> Path {
    let s = Array(d.utf8)
    var i = 0, path = Path(), now = CGPoint.zero, start = CGPoint.zero, lastControl: CGPoint?
    func char(_ c: Character) -> UInt8 { c.asciiValue! }
    func skip() { while i < s.count, s[i] == char(" ") || s[i] == char(",") { i += 1 } }
    func digit() -> Bool { i < s.count && s[i] >= 48 && s[i] <= 57 }
    func number() -> Double {
        skip()
        let from = i
        if s[i] == char("-") { i += 1 }
        while digit() { i += 1 }
        if i < s.count, s[i] == char(".") { i += 1; while digit() { i += 1 } }
        return Double(String(decoding: s[from..<i], as: UTF8.self)) ?? 0
    }
    func flag() -> Bool { skip(); i += 1; return s[i - 1] == char("1") }

    var command = Character("M")
    while true {
        skip()
        guard i < s.count else { break }
        if s[i] >= 65 { command = Character(UnicodeScalar(s[i])); i += 1 }
        let relative = command.isLowercase, from = now
        func point() -> CGPoint {
            let x = number(), y = number()
            return relative ? CGPoint(x: from.x + x, y: from.y + y) : CGPoint(x: x, y: y)
        }
        var control: CGPoint?
        switch command.uppercased() {
        case "M": now = point(); start = now; path.move(to: now); command = relative ? "l" : "L"
        case "L": now = point(); path.addLine(to: now)
        case "H": now.x = number() + (relative ? from.x : 0); path.addLine(to: now)
        case "V": now.y = number() + (relative ? from.y : 0); path.addLine(to: now)
        case "C":
            let a = point(), b = point()
            now = point(); control = b
            path.addCurve(to: now, control1: a, control2: b)
        case "S":
            let a = lastControl.map { CGPoint(x: 2 * from.x - $0.x, y: 2 * from.y - $0.y) } ?? from, b = point()
            now = point(); control = b
            path.addCurve(to: now, control1: a, control2: b)
        case "A":
            let rx = number(), ry = number(), turn = number() * .pi / 180, large = flag(), sweep = flag()
            now = point()
            path.arc(from: from, to: now, rx: rx, ry: ry, turn: turn, large: large, sweep: sweep)
        case "Z": path.closeSubpath(); now = start
        default: return path
        }
        lastControl = control
    }
    return path
}

private extension Path {
    // svg arcs only say where they end, so work out the middle first
    mutating func arc(from a: CGPoint, to b: CGPoint, rx: Double, ry: Double, turn: Double, large: Bool, sweep: Bool) {
        if a == b { return }
        let dx = (a.x - b.x) / 2, dy = (a.y - b.y) / 2
        let x = cos(turn) * dx + sin(turn) * dy, y = -sin(turn) * dx + cos(turn) * dy
        let grow = max(1, sqrt(x * x / (rx * rx) + y * y / (ry * ry))), rx = rx * grow, ry = ry * grow
        let under = rx * rx * y * y + ry * ry * x * x
        let k = sqrt(max(0, (rx * rx * ry * ry - under) / under)) * (large == sweep ? -1 : 1)
        let cx = k * rx * y / ry, cy = -k * ry * x / rx
        let from = atan2((y - cy) / ry, (x - cx) / rx)
        var sweepAngle = atan2((-y - cy) / ry, (-x - cx) / rx) - from
        if sweep, sweepAngle < 0 { sweepAngle += 2 * .pi }
        if !sweep, sweepAngle > 0 { sweepAngle -= 2 * .pi }
        let toPage = CGAffineTransform(translationX: (a.x + b.x) / 2, y: (a.y + b.y) / 2).rotated(by: turn).translatedBy(x: cx, y: cy).scaledBy(x: rx, y: ry)
        addRelativeArc(center: .zero, radius: 1, startAngle: .radians(from), delta: .radians(sweepAngle), transform: toPage)
    }
}

// little helpers so drawing reads like the svg did
extension GraphicsContext {
    func moved(_ x: Double, _ y: Double, rotate: Double = 0, scale sx: Double = 1, _ sy: Double? = nil) -> GraphicsContext {
        var c = self
        c.translateBy(x: x, y: y)
        if rotate != 0 { c.rotate(by: .degrees(rotate)) }
        if sx != 1 || sy != nil { c.scaleBy(x: sx, y: sy ?? sx) }
        return c
    }

    // scale around a point
    func scaled(_ sx: Double, _ sy: Double, around x: Double, _ y: Double, dy: Double = 0) -> GraphicsContext {
        moved(x, y + dy, scale: sx, sy).moved(-x, -y)
    }

    func faded(_ opacity: Double) -> GraphicsContext {
        var c = self
        c.opacity *= opacity
        return c
    }

    func fill(_ p: Path, _ color: UInt32, _ opacity: Double = 1) { fill(p, with: .color(Color(color).opacity(opacity))) }
    @MainActor func fill(_ d: String, _ color: UInt32, _ opacity: Double = 1) { fill(svg(d), color, opacity) }
    func stroke(_ p: Path, _ color: UInt32, _ width: Double, _ opacity: Double = 1) {
        stroke(p, with: .color(Color(color).opacity(opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func dot(_ x: Double, _ y: Double, _ r: Double, _ color: UInt32, _ opacity: Double = 1) {
        fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), color, opacity)
    }

    // y is the line the letters sit on
    func text(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ color: UInt32, _ opacity: Double = 1, centered: Bool = false) {
        let t = resolve(Text(s).font(.jua(size)).foregroundStyle(Color(color).opacity(opacity)))
        let box = t.measure(in: CGSize(width: 9999, height: 999))
        draw(t, at: CGPoint(x: centered ? x - box.width / 2 : x, y: y - t.firstBaseline(in: box)), anchor: .topLeading)
    }
}

extension Font {
    static func jua(_ size: Double) -> Font { .custom("Jua-Regular", fixedSize: size) }
}
func textWidth(_ s: String, _ size: Double) -> Double {
    (s as NSString).size(withAttributes: [.font: UIFont(name: "Jua-Regular", size: size) ?? .systemFont(ofSize: size)]).width
}
