import SwiftUI

// text that pops in word by word. [wobble] [shake] and [apple] work inside it
struct Word {
    struct Letter { var text: String, x: Double, width: Double, effect: String?, index: Int }
    var letters: [Letter] = [], middle = CGPoint.zero, width = 0.0, delay = 0.0
}

struct Words {
    var words: [Word] = [], size: Double, lines = 0, end = 0.0

    init(_ text: String, size: Double, width: Double, stagger: Double, pauses: Bool) {
        self.size = size
        var delay = 0.0, index = 0, effect: String?
        for line in text.split(separator: "\n") {
            var row: [Word] = []
            for raw in line.split(separator: " ") {
                var word = Word(), plain = ""
                func add(_ s: String, _ width: Double) {
                    word.letters.append(.init(text: s, x: word.width, width: width, effect: effect, index: index))
                    word.width += width
                }
                func flush() { if !plain.isEmpty { add(plain, textWidth(plain, size)); plain = "" } }
                var rest = raw[...]
                while let c = rest.first {
                    if c == "[", let close = rest.firstIndex(of: "]") {
                        flush()
                        let tag = rest[rest.index(after: rest.startIndex)..<close]
                        if tag == "apple" { add("[apple]", size * 0.95); index += 1 } else { effect = tag.hasPrefix("/") ? nil : String(tag) }
                        rest = rest[rest.index(after: close)...]
                    } else {
                        // letters with an effect move on their own
                        if effect == nil { plain.append(c) } else { add(String(c), textWidth(String(c), size)) }
                        index += 1
                        rest = rest.dropFirst()
                    }
                }
                flush()
                word.delay = delay
                end = delay
                delay += stagger + (pauses ? Self.pause(after: word) : 0)
                row.append(word)
            }
            place(row, width: width)
        }
        for i in words.indices { words[i].middle.y -= Double(lines) / 2 * size * 1.3 }
    }

    // wrap so the lines come out about the same length
    private mutating func place(_ row: [Word], width: Double) {
        let space = textWidth(" ", size)
        func wrap(_ limit: Double) -> [[Word]] {
            var out: [[Word]] = [[]], x = 0.0
            for w in row {
                if x > 0, x + w.width > limit { out.append([]); x = 0 }
                out[out.count - 1].append(w)
                x += w.width + space
            }
            return out
        }
        let count = wrap(width).count
        var low = row.map(\.width).max() ?? 0, high = width
        while high - low > 1 {
            let mid = (low + high) / 2
            if wrap(mid).count > count { low = mid } else { high = mid }
        }
        for line in wrap(high) {
            var x = -(line.reduce(0) { $0 + $1.width } + space * Double(line.count - 1)) / 2
            for var w in line {
                w.middle = CGPoint(x: x + w.width / 2, y: (Double(lines) + 0.5) * size * 1.3)
                x += w.width + space
                words.append(w)
            }
            lines += 1
        }
    }

    private static func pause(after w: Word) -> Double {
        var t = w.letters.map(\.text).joined()
        if t.contains("[apple]") { t = "a" + t.replacingOccurrences(of: "[apple]", with: "") }
        while let last = t.last, "\"')".contains(last) { t.removeLast() }
        if !t.contains(where: { $0.isLetter || $0.isNumber }) { return -0.08 }
        return ".!?".contains(t.last!) ? 0.38 : ",;:".contains(t.last!) ? 0.18 : 0
    }

    // since: seconds since it started, time: keeps the wobble going
    @MainActor func draw(_ ctx: GraphicsContext, since: Double, time: Double, fade: Double, length: Double, glow: Bool) {
        let ease = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.19, y: 1), endControlPoint: UnitPoint(x: 0.22, y: 1))
        for w in words {
            let t = since - w.delay
            if t <= 0 { continue }
            let e = ease.value(at: clamp(t / length))
            var c = ctx.moved(w.middle.x, w.middle.y + size * 0.13, scale: mix(1.35, 1, e)).moved(0, -size * 0.13)
            c.opacity *= fade > 0 ? clamp(t / fade) : e
            if glow, t < 0.3 {
                let g = t < 0.05 ? t / 0.05 : 1 - (t - 0.05) / 0.25
                c.addFilter(.shadow(color: .white.opacity(0.55 * g), radius: size * 0.09 * g))
            }
            for l in w.letters {
                var p = c.moved(l.x + l.width / 2 - w.width / 2, 0)
                if l.effect == "wobble", time > 0 {
                    let q = wave(time + Double(l.index) * 0.11, 0.75)
                    p = p.moved(0, size * mix(0.07, -0.07, q), rotate: mix(-4, 4, q))
                } else if l.effect == "shake", time > 0 {
                    let pose = [(0.03, -0.02, 1.5), (-0.03, 0.02, -1), (0.02, 0.03, -1.5), (-0.02, -0.03, 1)][Int((time + Double(l.index) * 0.04) / 0.04) % 4]
                    p = p.moved(size * pose.0, size * pose.1, rotate: pose.2)
                }
                if l.text == "[apple]" {
                    let s = size * 0.85 / 1000
                    p.moved(-size * 0.05 - 407 * s, size * 0.38 - 1000 * s, scale: s).fill(appleLogo, cream)
                } else {
                    p.text(l.text, 0, size * 0.3, size, cream, centered: true)
                }
            }
        }
    }
}
