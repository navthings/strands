import SwiftUI

// credit to fallen.hackclub.com for the dialogue box

struct Line {
    var id = ""
    var text: String
    var choices: [(label: String, next: String)] = []
    var asksName = false
}

let intro = [
    Line(text: "hey [wobble][apple]apple judge![/wobble]", choices: [("hey!", "nav"), ("who are you?", "nav")]),
    Line(id: "nav", text: "i'm nav :)\nwhat should i call you?", asksName: true),
    Line(text: "nice to meet you, [wobble]{{name}}[/wobble].\nyou know snakes and ladders?", choices: [("obviously", "india"), ("kinda?", "india")]),
    Line(id: "india", text: "it actually comes from india!\nit was called [wobble]moksha patam[/wobble]"),
    Line(text: "every ladder was a [wobble]virtue[/wobble],\nevery snake was a [shake]vice[/shake]"),
    Line(text: "and on the old boards, the snakes\nwere wayy longer than the ladders"),
    canTable
        ? Line(text: "wanna play, [wobble]{{name}}[/wobble]?\nit's way cooler on a real table", choices: [("yeah, on my table (camera)", "table"), ("yeah, on screen", "end")])
        : Line(text: "wanna play, [wobble]{{name}}[/wobble]?", choices: [("yeah, on screen", "end"), ("yeah, on my table (camera)", "table")]),
    Line(id: "table", text: "this one can't do the table bit\nso let's do on screen for now"),
]

struct DialogView: View {
    @Binding var name: String
    let open: (Screen) -> Void

    @State private var i = 0
    @State private var started = Date.distantFuture
    @State private var ready = false
    @State private var shown = false
    @State private var bump = false
    @State private var gone = false
    @State private var selected: Int?
    @State private var typed = ""
    @State private var hint = false
    @State private var hinted = false
    @State private var size = CGSize.zero
    @FocusState private var focus: Focus?
    @Environment(\.accessibilityReduceMotion) private var still
    private enum Focus { case keys, field }

    private var line: Line { intro[i] }
    // everything is sized off this, so it scales with the window
    private var u: Double { min(size.width * 0.94 / 974, (size.height - 32) * 0.6 / 420, 1.2) }
    private var words: Words {
        let text = line.text.replacingOccurrences(of: "{{name}}", with: name)
        var fit = 40.0
        while true { // shrink long lines until they fit on two
            let w = Words(text, size: fit * u, width: 688 * u, stagger: 0.12, pauses: true)
            if w.lines <= 2 || fit <= 32 { return w }
            fit -= 1
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(.rect).onTapGesture(perform: next)
            if u > 0 {
                box
                    .overlay(alignment: .topTrailing) {
                        Text(onMac ? "click or press space" : "tap to continue")
                            .font(.jua(15)).foregroundStyle(Color(faded))
                            .opacity(hint ? 1 : 0).animation(.easeInOut(duration: 0.4), value: hint)
                            .fixedSize().offset(x: -60 * u, y: -18 * u - 18)
                    }
                    .overlay(alignment: .bottomTrailing) { answers.offset(x: -63.6 * u, y: -173.3 * u).accessibilitySortPriority(1) }
                    .padding(.bottom, 32 + 40 * u)
                    .offset(y: gone ? 80 : 0)
                    .opacity(gone ? 0 : 1)
            }
            HStack(spacing: 14) {
                Link("nav", destination: URL(string: "https://navthings.github.io")!).contentShape(Rectangle().inset(by: -7))
                Button("credits") { open(.credits) }.contentShape(Rectangle().inset(by: -7))
                Button("play") { open(.game) }.contentShape(Rectangle().inset(by: -7))
            }
            .font(.jua(13)).foregroundStyle(Color(faded)).buttonStyle(.plain)
            .padding(.bottom, 10)
            .opacity(gone ? 0 : 1)
        }
        .ignoresSafeArea(.container)
        .background { // the real size, even when the keyboard is up
            Color.clear.onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }.ignoresSafeArea()
        }
        .focusable().focusEffectDisabled().focused($focus, equals: .keys)
        .onKeyPress(action: key)
        .task {
            focus = .keys
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation(.interpolatingSpring(stiffness: 380, damping: 24)) { shown = true }
            go(to: 0)
        }
    }

    private var box: some View {
        WobblyBox(words: words, u: u, started: started)
        .overlay(alignment: .bottomTrailing) {
            if ready, line.choices.isEmpty, !line.asksName { NextArrow(u: u, still: still) }
        }
        .scaleEffect(bump ? 0.992 : 1)
        .scaleEffect(shown ? 1 : 0.6, anchor: .bottom)
        .offset(y: shown ? 0 : 60)
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(line.text.replacingOccurrences(of: "{{name}}", with: name).replacing(/\[.*?\]/, with: ""))
    }

    // the card with the answers
    @ViewBuilder private var answers: some View {
        if ready, !line.choices.isEmpty || line.asksName {
            Group {
                if line.asksName { nameField } else { choices }
            }
            .background(Color(0x3E2E26), in: .rect(cornerRadius: 16 * u, style: .circular))
            .clipShape(.rect(cornerRadius: 16 * u, style: .circular))
            .fixedSize()
            .rotationEffect(.degrees(1.41))
            .transition(.asymmetric(
                insertion: .modifier(active: Entering(y: 40 * u, scale: 0.4, turn: 10, opacity: 0), identity: Entering()),
                removal: .modifier(active: Entering(y: 12, scale: 0.8, opacity: 0), identity: Entering()).animation(.easeOut(duration: 0.14))))
            .id(i)
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(line.choices.indices, id: \.self) { k in
                Button { choose(k) } label: {
                    Text(line.choices[k].label).font(.jua(28 * u)).foregroundStyle(Color(cream)).frame(height: 33.6 * u)
                }
                .buttonStyle(Choice(u: u, on: selected == k, first: k == 0))
                .onHover { selected = $0 ? k : nil }
            }
        }
        .frame(minWidth: 285 * u)
    }

    private var nameField: some View {
        HStack(spacing: 12 * u) {
            TextField("", text: $typed, prompt: Text("your name").foregroundStyle(Color(cream).opacity(0.45)))
                .font(.jua(max(16, 28 * u))).foregroundStyle(Color(cream)).tint(Color(orange))
                .textFieldStyle(.plain).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.done)
                .focused($focus, equals: .field).onSubmit(saveName)
                .onChange(of: typed) { typed = String(typed.prefix(20)) }
                .frame(width: 300 * u)
            Button(action: saveName) {
                Text("ok").font(.jua(max(15, 24 * u))).foregroundStyle(Color(cream))
                    .padding(.horizontal, 20 * u).padding(.vertical, 8 * u)
                    .background(Color(orange), in: .rect(cornerRadius: 10 * u, style: .circular))
            }
            .buttonStyle(.plain)
        }
        .padding([.vertical, .trailing], 12 * u).padding(.leading, 28 * u)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            focus = .field
        }
    }

    // flow
    private func go(to n: Int) {
        withAnimation(.easeOut(duration: 0.14)) { ready = false }
        hint = false
        selected = nil
        i = n
        started = .now
        if n > 0 {
            bump = true
            withAnimation(.interpolatingSpring(stiffness: 600, damping: 30)) { bump = false }
        }
        let wait = still ? 0 : words.end + 0.4
        Task {
            try? await Task.sleep(for: .seconds(wait))
            if i == n { finish() }
        }
    }
    private func finish() { // all the words are in
        if ready { return }
        started = .distantPast
        withAnimation(.interpolatingSpring(mass: 0.9, stiffness: 420, damping: 22)) { ready = true }
        if line.choices.isEmpty, !line.asksName, !hinted {
            hint = true
            hinted = true
        }
    }
    private func next() {
        if !ready { return finish() }
        if line.choices.isEmpty, !line.asksName { i + 1 < intro.count ? go(to: i + 1) : leave() }
    }
    private func choose(_ k: Int) {
        if !ready || gone { return }
        let to = line.choices[k].next
        if to == "end" { return leave() }
        if to == "table", canTable { return leave(to: .table) }
        go(to: intro.firstIndex { $0.id == to }!)
    }
    private func saveName() {
        if !ready { return }
        let clean = typed.trimmingCharacters(in: .whitespaces)
        name = clean.isEmpty ? "friend" : clean
        focus = .keys
        go(to: i + 1)
    }
    private func leave(to screen: Screen = .game) {
        if gone { return }
        withAnimation(.easeIn(duration: 0.25)) { gone = true }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            open(screen)
        }
    }
    private func key(_ press: KeyPress) -> KeyPress.Result {
        if focus == .field { return .ignored }
        let count = ready ? line.choices.count : 0
        switch press.key {
        case .downArrow where count > 0: selected = ((selected ?? -1) + 1) % count
        case .upArrow where count > 0: selected = ((selected ?? 0) + count - 1) % count
        case .return, .space: count > 0 ? choose(selected ?? 0) : next()
        default:
            guard let n = Int(press.characters), 1...max(1, count) ~= n, count > 0 else { return .ignored }
            choose(n - 1)
        }
        return .handled
    }
}

// the box and the words in it
struct WobblyBox: View {
    let words: Words, u: Double, started: Date
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let pad = 26 * u // room to wobble
                ctx.moved(pad - 25.63 * u, pad - 25.66 * u, scale: 1025.26 * u / 1200, 252.32 * u / 295)
                    .fill(wobblyBox(still ? 0 : t * 0.15), ink)
                words.draw(ctx.moved(size.width / 2, size.height / 2), since: still ? 99 : time.date.timeIntervalSince(started),
                           time: still ? 0 : t, fade: 0.05, length: 0.4, glow: true)
            }
            .padding(-26 * u)
        }
        .frame(width: 974 * u, height: 201 * u)
    }
}

let onMac = ProcessInfo.processInfo.isiOSAppOnMac || ProcessInfo.processInfo.isMacCatalystApp

private struct Choice: ButtonStyle {
    let u: Double, on: Bool, first: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: (configuration.isPressed ? -6 : on ? 10 : 0) * u)
            .animation(.interpolatingSpring(mass: 0.6, stiffness: 700, damping: 24), value: configuration.isPressed)
            .animation(.interpolatingSpring(mass: 0.6, stiffness: 700, damping: 24), value: on)
            .padding(.horizontal, 33 * u).padding(.vertical, 15 * u)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(0x55423A).opacity(on || configuration.isPressed ? 1 : 0).animation(.easeOut(duration: 0.18), value: on || configuration.isPressed))
            .overlay(alignment: .top) {
                if !first {
                    Dashes().stroke(Color(cream).opacity(0.5), style: StrokeStyle(lineWidth: max(1, u), dash: [3, 3])).frame(height: 1)
                }
            }
            .contentShape(.rect)
    }
    private struct Dashes: Shape {
        func path(in r: CGRect) -> Path { var p = Path(); p.line(r.minX, r.midY, r.maxX, r.midY); return p }
    }
}

private struct Entering: ViewModifier {
    var y = 0.0, scale = 1.0, turn = 0.0, opacity = 1.0
    func body(content: Content) -> some View {
        content.rotationEffect(.degrees(turn)).scaleEffect(scale).offset(y: y).opacity(opacity)
    }
}

private struct NextArrow: View {
    let u: Double, still: Bool
    @State private var shown = false
    var body: some View {
        TimelineView(.animation(paused: still)) { time in
            Canvas { ctx, size in
                let nudge = still ? 0 : 3 * wave(time.date.timeIntervalSinceReferenceDate, 0.8)
                ctx.moved(size.width / 2 + nudge, size.height / 2, rotate: -88.64, scale: u).moved(-15.97, -11.13).fill(nextArrow, orange)
            }
        }
        .frame(width: 40 * u, height: 44 * u)
        .scaleEffect(shown ? 1 : 0)
        .opacity(shown ? 1 : 0)
        .offset(x: -(50 - 8.5) * u, y: -(29.6 - 5.8) * u)
        .onAppear { withAnimation(.interpolatingSpring(stiffness: 520, damping: 18)) { shown = true } }
    }
}

// the box outline, always moving a bit
private let waves: [(lobes: Double, speed: Double, phase: Double, size: Double)] = (0..<4).map { k in
    func r(_ i: Int) -> Double { let x = sin(7 * 12.9898 + Double(i) * 78.233) * 43758.5453; return x - floor(x) }
    return (1 + floor(r(k) * 5), (0.1 + r(k + 10) * 0.25) * (r(k + 20) < 0.5 ? -1 : 1), r(k + 30) * .pi * 2, 1 / Double(k + 1))
}

func wobblyBox(_ time: Double) -> Path {
    let w = 1140.0, h = 235.0, pad = 30.0, r = 45.0, count = 36
    let sw = w - 2 * r, sh = h - 2 * r, arc = .pi * r / 2
    // walk round a rounded rectangle
    func edge(_ t: Double) -> CGPoint {
        var d = t * (2 * sw + 2 * sh + 4 * arc)
        func corner(_ x: Double, _ y: Double, _ from: Double) -> CGPoint {
            CGPoint(x: pad + x + r * cos(from + d / r), y: pad + y + r * sin(from + d / r))
        }
        if d < sw { return CGPoint(x: pad + r + d, y: pad) }
        d -= sw
        if d < arc { return corner(w - r, r, -.pi / 2) }
        d -= arc
        if d < sh { return CGPoint(x: pad + w, y: pad + r + d) }
        d -= sh
        if d < arc { return corner(w - r, h - r, 0) }
        d -= arc
        if d < sw { return CGPoint(x: pad + w - r - d, y: pad + h) }
        d -= sw
        if d < arc { return corner(r, h - r, .pi / 2) }
        d -= arc
        if d < sh { return CGPoint(x: pad, y: pad + h - r - d) }
        d -= sh
        return corner(r, r, .pi)
    }
    let total = waves.reduce(0) { $0 + $1.size }
    let points = (0..<count).map { i in
        let t = Double(i) / Double(count), p = edge(t), dx = p.x - pad - w / 2, dy = p.y - pad - h / 2, length = hypot(dx, dy)
        let off = waves.reduce(0) { $0 + $1.size * sin(t * .pi * 2 * $1.lobes + $1.phase + time * $1.speed * .pi * 2) } / total * 19
        return CGPoint(x: p.x + dx / length * off, y: p.y + dy / length * off)
    }
    var path = Path()
    path.move(to: points[0])
    for i in 0..<count {
        let a = points[(i + count - 1) % count], b = points[i], c = points[(i + 1) % count], d = points[(i + 2) % count]
        path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                      control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
    }
    path.closeSubpath()
    return path
}
