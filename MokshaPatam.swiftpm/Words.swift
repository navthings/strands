import SwiftUI

struct Word {
    struct Letter {
        var text: String
        var x: Double
        var width: Double
        var effect: String?
        var index: Int
    }

    var letters: [Letter] = []
    var middle = CGPoint.zero
    var width = 0.0
    var delay = 0.0
}

struct Words {
    var words: [Word] = []
    var size: Double
    var lines = 0
    var end = 0.0

    private var effect: String?
    private var letterCount = 0

    init(_ text: String, size: Double, width: Double, stagger: Double, pauses: Bool) {
        self.size = size
        var delay = 0.0
        for line in text.split(separator: "\n") {
            var row: [Word] = []
            for text in line.split(separator: " ") {
                var word = read(text)
                word.delay = delay
                end = delay
                delay += stagger
                if pauses { delay += pause(after: word) }
                row.append(word)
            }
            place(row, width: width)
        }
        for i in words.indices {
            words[i].middle.y -= Double(lines) / 2 * size * 1.3
        }
    }

    // reading
    private mutating func read(_ text: Substring) -> Word {
        var word = Word()
        var plain = ""
        var rest = text

        while let letter = rest.first {
            if letter == "[", let close = rest.firstIndex(of: "]") {
                add(&plain, to: &word)
                let tag = rest[..<close].dropFirst()
                if tag == "apple" {
                    add("[apple]", width: size * 0.95, to: &word)
                    letterCount += 1
                } else {
                    effect = tag.hasPrefix("/") ? nil : String(tag)
                }
                rest = rest[close...].dropFirst()
            } else {
                if effect == nil {
                    plain.append(letter)
                } else {
                    add(String(letter), width: textWidth(String(letter), size), to: &word)
                }
                letterCount += 1
                rest = rest.dropFirst()
            }
        }
        add(&plain, to: &word)
        return word
    }

    private func add(_ plain: inout String, to word: inout Word) {
        if plain.isEmpty { return }
        add(plain, width: textWidth(plain, size), to: &word)
        plain = ""
    }

    private func add(_ text: String, width: Double, to word: inout Word) {
        word.letters.append(Word.Letter(text: text, x: word.width, width: width, effect: effect, index: letterCount))
        word.width += width
    }

    private func pause(after word: Word) -> Double {
        if word.letters.contains(where: { $0.text == "[apple]" }) { return 0 }
        var text = word.letters.map(\.text).joined()
        while let last = text.last, "\"')".contains(last) { text.removeLast() }
        if !text.contains(where: { $0.isLetter || $0.isNumber }) { return -0.08 }
        if ".!?".contains(text.last!) { return 0.38 }
        if ",;:".contains(text.last!) { return 0.18 }
        return 0
    }

    // wrapping
    private mutating func place(_ row: [Word], width: Double) {
        let space = textWidth(" ", size)
        let count = wrap(row, width, space).count
        var narrow = row.map(\.width).max() ?? 0
        var wide = width
        while wide - narrow > 1 {
            let middle = (narrow + wide) / 2
            if wrap(row, middle, space).count > count { narrow = middle } else { wide = middle }
        }

        for line in wrap(row, wide, space) {
            let length = line.reduce(0) { $0 + $1.width } + space * Double(line.count - 1)
            var x = -length / 2
            for var word in line {
                word.middle = CGPoint(x: x + word.width / 2, y: (Double(lines) + 0.5) * size * 1.3)
                x += word.width + space
                words.append(word)
            }
            lines += 1
        }
    }

    private func wrap(_ row: [Word], _ width: Double, _ space: Double) -> [[Word]] {
        var lines: [[Word]] = [[]]
        var x = 0.0
        for word in row {
            if x > 0, x + word.width > width {
                lines.append([])
                x = 0
            }
            lines[lines.count - 1].append(word)
            x += word.width + space
        }
        return lines
    }

    // drawing
    @MainActor func draw(_ ctx: GraphicsContext, since: Double, time: Double, fade: Double, length: Double, glow: Bool) {
        let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.19, y: 1), endControlPoint: UnitPoint(x: 0.22, y: 1))
        for word in words {
            let age = since - word.delay
            if age <= 0 { continue }
            let t = curve.value(at: clamp(age / length))
            let shown = fade > 0 ? clamp(age / fade) : t
            var copy = ctx.faded(shown).scaled(mix(1.35, 1, t), mix(1.35, 1, t), around: word.middle.x, word.middle.y + size * 0.13)
            if glow, age < 0.3 {
                let shine = age < 0.05 ? age / 0.05 : 1 - (age - 0.05) / 0.25
                copy.addFilter(.shadow(color: .white.opacity(0.55 * shine), radius: size * 0.09 * shine))
            }
            for letter in word.letters {
                let x = word.middle.x + letter.x + letter.width / 2 - word.width / 2
                draw(letter, animate(copy.moved(x, word.middle.y), letter, time))
            }
        }
    }

    private func animate(_ ctx: GraphicsContext, _ letter: Word.Letter, _ time: Double) -> GraphicsContext {
        if time <= 0 { return ctx }
        if letter.effect == "wobble" {
            let t = wave(time + Double(letter.index) * 0.11, 0.75)
            return ctx.moved(0, size * mix(0.07, -0.07, t), rotate: mix(-4, 4, t))
        }
        if letter.effect == "shake" {
            let poses = [(0.03, -0.02, 1.5), (-0.03, 0.02, -1), (0.02, 0.03, -1.5), (-0.02, -0.03, 1)]
            let (x, y, turn) = poses[Int((time + Double(letter.index) * 0.04) / 0.04) % 4]
            return ctx.moved(size * x, size * y, rotate: turn)
        }
        return ctx
    }

    @MainActor private func draw(_ letter: Word.Letter, _ ctx: GraphicsContext) {
        if letter.text == "[apple]" {
            let scale = size * 0.85 / 1000
            ctx.moved(-size * 0.05 - 407 * scale, size * 0.38 - 1000 * scale, scale: scale).fill(appleLogo, cream)
        } else {
            ctx.text(letter.text, 0, size * 0.3, size, cream, centered: true)
        }
    }
}
