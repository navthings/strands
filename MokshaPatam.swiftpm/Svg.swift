import SwiftUI

@MainActor private var cache: [String: Path] = [:]

@MainActor func svg(_ text: String) -> Path {
    if let path = cache[text] { return path }
    var parser = SvgParser(text)
    let path = parser.parse()
    cache[text] = path
    return path
}

private struct SvgParser {
    private let letters: [Character]
    private var i = 0
    private var path = Path()
    private var pen = CGPoint.zero
    private var start = CGPoint.zero
    private var relative = false

    init(_ text: String) {
        letters = Array(text)
    }

    mutating func parse() -> Path {
        var command = Character("M")
        var lastControl: CGPoint?

        while true {
            skipSpaces()
            guard i < letters.count else { return path }
            if letters[i].isLetter {
                command = letters[i]
                i += 1
            }
            relative = command.isLowercase
            let from = pen
            var control: CGPoint?

            switch command.uppercased() {
            case "M":
                pen = point()
                start = pen
                path.move(to: pen)
                command = relative ? "l" : "L"
            case "L":
                pen = point()
                path.addLine(to: pen)
            case "H":
                pen.x = number() + (relative ? from.x : 0)
                path.addLine(to: pen)
            case "V":
                pen.y = number() + (relative ? from.y : 0)
                path.addLine(to: pen)
            case "C":
                let first = point()
                let second = point()
                curve(first, second)
                control = second
            case "S":
                let last = lastControl ?? from
                let first = CGPoint(x: 2 * from.x - last.x, y: 2 * from.y - last.y)
                let second = point()
                curve(first, second)
                control = second
            case "A":
                arc(from: from)
            case "Z":
                path.closeSubpath()
                pen = start
            default:
                return path
            }
            lastControl = control
        }
    }

    // reading
    private var onDigit: Bool {
        i < letters.count && letters[i].isNumber
    }

    private mutating func skipSpaces() {
        while i < letters.count, letters[i] == " " || letters[i] == "," { i += 1 }
    }

    private mutating func number() -> Double {
        skipSpaces()
        let first = i
        if letters[i] == "-" { i += 1 }
        while onDigit { i += 1 }
        if i < letters.count, letters[i] == "." {
            i += 1
            while onDigit { i += 1 }
        }
        return Double(String(letters[first..<i])) ?? 0
    }

    private mutating func flag() -> Bool {
        skipSpaces()
        i += 1
        return letters[i - 1] == "1"
    }

    private mutating func point() -> CGPoint {
        let x = number()
        let y = number()
        return relative ? CGPoint(x: pen.x + x, y: pen.y + y) : CGPoint(x: x, y: y)
    }

    // drawing
    private mutating func curve(_ first: CGPoint, _ second: CGPoint) {
        pen = point()
        path.addCurve(to: pen, control1: first, control2: second)
    }

    private mutating func arc(from a: CGPoint) {
        var rx = number()
        var ry = number()
        let tilt = number() * .pi / 180
        let large = flag()
        let clockwise = flag()
        let b = point()
        pen = b
        if a == b { return }

        let dx = (a.x - b.x) / 2
        let dy = (a.y - b.y) / 2
        let x = cos(tilt) * dx + sin(tilt) * dy
        let y = -sin(tilt) * dx + cos(tilt) * dy

        let grow = max(1, hypot(x / rx, y / ry))
        rx *= grow
        ry *= grow

        let under = pow(rx * y, 2) + pow(ry * x, 2)
        var k = sqrt(max(0, pow(rx * ry, 2) - under) / under)
        if large == clockwise { k = -k }
        let center = CGPoint(x: k * rx * y / ry, y: -k * ry * x / rx)

        let first = atan2((y - center.y) / ry, (x - center.x) / rx)
        let last = atan2((-y - center.y) / ry, (-x - center.x) / rx)
        var sweep = last - first
        if clockwise, sweep < 0 { sweep += 2 * .pi }
        if !clockwise, sweep > 0 { sweep -= 2 * .pi }

        let place = CGAffineTransform(translationX: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            .rotated(by: tilt)
            .translatedBy(x: center.x, y: center.y)
            .scaledBy(x: rx, y: ry)
        path.addRelativeArc(center: .zero, radius: 1, startAngle: .radians(first), delta: .radians(sweep), transform: place)
    }
}
