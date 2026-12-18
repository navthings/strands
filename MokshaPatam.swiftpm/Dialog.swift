import SwiftUI

// fallen
struct Line {
    struct Choice {
        var label: String
        var next: String
    }

    var id = ""
    var text: String
    var choices: [Choice] = []
    var asksName = false

    var waitsForTap: Bool {
        choices.isEmpty && !asksName
    }
}

private let onTable = Line.Choice(label: "yeah, on my table (camera)", next: "table")
private let onScreen = Line.Choice(label: "yeah, on screen", next: "end")
private let wannaPlay = "wanna play, [wobble]{{name}}[/wobble]?"

let intro = [
    Line(text: "hey [wobble][apple]apple judge![/wobble]", choices: [
        Line.Choice(label: "hey!", next: "nav"),
        Line.Choice(label: "who are you?", next: "nav"),
    ]),
    Line(id: "nav", text: "i'm nav :)\nwhat should i call you?", asksName: true),
    Line(text: "nice to meet you, [wobble]{{name}}[/wobble].\nyou know snakes and ladders?", choices: [
        Line.Choice(label: "obviously", next: "india"),
        Line.Choice(label: "kinda?", next: "india"),
    ]),
    Line(id: "india", text: "it actually comes from india!\nit was called [wobble]moksha patam[/wobble]"),
    Line(text: "every ladder was a [wobble]virtue[/wobble],\nevery snake was a [shake]vice[/shake]"),
    Line(text: "and on the old boards, the snakes\nwere wayy longer than the ladders"),
    canTable
        ? Line(text: wannaPlay + "\nit's way cooler on a real table", choices: [onTable, onScreen])
        : Line(text: wannaPlay, choices: [onScreen, onTable]),
    Line(id: "table", text: "this one can't do the table bit\nso let's do on screen for now"),
]

struct DialogView: View {
    @Binding var name: String
    let open: (Screen) -> Void

    @State private var current = 0
    @State private var started = Date.distantFuture
    @State private var ready = false
    @State private var shown = false
    @State private var bumped = false
    @State private var leaving = false
    @State private var selected: Int?
    @State private var typedName = ""
    @State private var showHint = false
    @State private var hadHint = false
    @State private var size = CGSize.zero
    @FocusState private var focus: Focus?
    @Environment(\.accessibilityReduceMotion) private var still

    private enum Focus {
        case keys, field
    }

    private var line: Line {
        intro[current]
    }

    private var text: String {
        line.text.replacingOccurrences(of: "{{name}}", with: name)
    }

    private var scale: Double {
        min(size.width * 0.94 / 974, (size.height - 32) * 0.6 / 420, 1.2)
    }

    private var words: Words {
        var fontSize = 40.0
        while true {
            let words = Words(text, size: fontSize * scale, width: 688 * scale, stagger: 0.12, pauses: true)
            if words.lines <= 2 || fontSize <= 32 { return words }
            fontSize -= 1
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(.rect).onTapGesture(perform: next)
            if scale > 0 { dialog }
            footer
        }
        .ignoresSafeArea(.container)
        .background {
            Color.clear
                .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
                .ignoresSafeArea()
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focus, equals: .keys)
        .onKeyPress(action: pressKey)
        .task {
            focus = .keys
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation(.interpolatingSpring(stiffness: 380, damping: 24)) { shown = true }
            show(0)
        }
    }

    private var dialog: some View {
        box
            .overlay(alignment: .topTrailing) {
                hint.offset(x: -60 * scale, y: -18 * scale - 18)
            }
            .overlay(alignment: .bottomTrailing) {
                answers
                    .offset(x: -63.6 * scale, y: -173.3 * scale)
                    .accessibilitySortPriority(1)
            }
            .padding(.bottom, 32 + 40 * scale)
            .offset(y: leaving ? 80 : 0)
            .opacity(leaving ? 0 : 1)
    }

    private var box: some View {
        WobblyBox(words: words, scale: scale, started: started)
            .overlay(alignment: .bottomTrailing) {
                if ready, line.waitsForTap { NextArrow(scale: scale, still: still) }
            }
            .scaleEffect(bumped ? 0.992 : 1)
            .scaleEffect(shown ? 1 : 0.6, anchor: .bottom)
            .offset(y: shown ? 0 : 60)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text.replacing(/\[.*?\]/, with: ""))
    }

    private var hint: some View {
        Text(onMac ? "click or press space" : "tap to continue")
            .font(.jua(15))
            .foregroundStyle(Color(faded))
            .opacity(showHint ? 1 : 0)
            .animation(.easeInOut(duration: 0.4), value: showHint)
            .fixedSize()
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Link("nav", destination: URL(string: "https://navthings.github.io")!)
                .contentShape(Rectangle().inset(by: -7))
            Button("credits") { open(.credits) }
                .contentShape(Rectangle().inset(by: -7))
            Button("play") { open(.game) }
                .contentShape(Rectangle().inset(by: -7))
        }
        .font(.jua(13))
        .foregroundStyle(Color(faded))
        .buttonStyle(.plain)
        .padding(.bottom, 10)
        .opacity(leaving ? 0 : 1)
    }

    // answers
    @ViewBuilder private var answers: some View {
        if ready, !line.waitsForTap {
            Group {
                if line.asksName { nameField } else { choices }
            }
            .background(Color(0x3E2E26))
            .clipShape(.rect(cornerRadius: 16 * scale, style: .circular))
            .fixedSize()
            .rotationEffect(.degrees(1.41))
            .transition(.asymmetric(
                insertion: .modifier(active: Pose(y: 40 * scale, scale: 0.4, turn: 10, opacity: 0), identity: Pose()),
                removal: .modifier(active: Pose(y: 12, scale: 0.8, opacity: 0), identity: Pose()).animation(.easeOut(duration: 0.14))
            ))
            .id(current)
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(line.choices.indices, id: \.self) { i in
                Button { choose(i) } label: {
                    Text(line.choices[i].label)
                        .font(.jua(28 * scale))
                        .foregroundStyle(Color(cream))
                        .frame(height: 33.6 * scale)
                }
                .buttonStyle(ChoiceStyle(scale: scale, selected: selected == i, first: i == 0))
                .onHover { selected = $0 ? i : nil }
            }
        }
        .frame(minWidth: 285 * scale)
    }

    private var nameField: some View {
        HStack(spacing: 12 * scale) {
            TextField("", text: $typedName, prompt: Text("your name").foregroundStyle(Color(cream).opacity(0.45)))
                .font(.jua(max(16, 28 * scale)))
                .foregroundStyle(Color(cream))
                .tint(Color(orange))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .focused($focus, equals: .field)
                .onSubmit(saveName)
                .onChange(of: typedName) { typedName = String(typedName.prefix(20)) }
                .frame(width: 300 * scale)
            Button(action: saveName) {
                Text("ok")
                    .font(.jua(max(15, 24 * scale)))
                    .foregroundStyle(Color(cream))
                    .padding(.horizontal, 20 * scale)
                    .padding(.vertical, 8 * scale)
                    .background(Color(orange), in: .rect(cornerRadius: 10 * scale, style: .circular))
            }
            .buttonStyle(.plain)
        }
        .padding([.vertical, .trailing], 12 * scale)
        .padding(.leading, 28 * scale)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            focus = .field
        }
    }

    // flow
    private func show(_ i: Int) {
        withAnimation(.easeOut(duration: 0.14)) { ready = false }
        showHint = false
        selected = nil
        current = i
        started = .now
        if i > 0 {
            bumped = true
            withAnimation(.interpolatingSpring(stiffness: 600, damping: 30)) { bumped = false }
        }
        let wait = still ? 0 : words.end + 0.4
        Task {
            try? await Task.sleep(for: .seconds(wait))
            if current == i { finishLine() }
        }
    }

    private func finishLine() {
        if ready { return }
        started = .distantPast
        withAnimation(.interpolatingSpring(mass: 0.9, stiffness: 420, damping: 22)) { ready = true }
        if line.waitsForTap, !hadHint {
            showHint = true
            hadHint = true
        }
    }

    private func next() {
        if !ready {
            finishLine()
        } else if line.waitsForTap {
            if current + 1 < intro.count { show(current + 1) } else { leave(to: .game) }
        }
    }

    private func choose(_ i: Int) {
        if !ready || leaving { return }
        let next = line.choices[i].next
        if next == "end" {
            leave(to: .game)
        } else if next == "table", canTable {
            leave(to: .table)
        } else {
            show(intro.firstIndex { $0.id == next }!)
        }
    }

    private func saveName() {
        if !ready { return }
        let trimmed = typedName.trimmingCharacters(in: .whitespaces)
        name = trimmed.isEmpty ? "friend" : trimmed
        focus = .keys
        show(current + 1)
    }

    private func leave(to screen: Screen) {
        if leaving { return }
        withAnimation(.easeIn(duration: 0.25)) { leaving = true }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            open(screen)
        }
    }

    private func pressKey(_ press: KeyPress) -> KeyPress.Result {
        if focus == .field { return .ignored }
        let count = ready ? line.choices.count : 0

        switch press.key {
        case .downArrow where count > 0:
            selected = ((selected ?? -1) + 1) % count
        case .upArrow where count > 0:
            selected = ((selected ?? 0) + count - 1) % count
        case .return, .space:
            if count > 0 { choose(selected ?? 0) } else { next() }
        default:
            guard let number = Int(press.characters), number > 0, number <= count else { return .ignored }
            choose(number - 1)
        }
        return .handled
    }
}

// pieces
private struct ChoiceStyle: ButtonStyle {
    let scale: Double
    let selected: Bool
    let first: Bool
    private let spring = Animation.interpolatingSpring(mass: 0.6, stiffness: 700, damping: 24)

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let nudge = pressed ? -6.0 : selected ? 10.0 : 0

        configuration.label
            .offset(x: nudge * scale)
            .animation(spring, value: nudge)
            .padding(.horizontal, 33 * scale)
            .padding(.vertical, 15 * scale)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Color(0x55423A)
                    .opacity(selected || pressed ? 1 : 0)
                    .animation(.easeOut(duration: 0.18), value: selected || pressed)
            }
            .overlay(alignment: .top) {
                if !first { dashes }
            }
            .contentShape(.rect)
    }

    private var dashes: some View {
        GeometryReader { geo in
            Path { $0.line(0, 0.5, geo.size.width, 0.5) }
                .stroke(Color(cream).opacity(0.5), style: StrokeStyle(lineWidth: max(1, scale), dash: [3, 3]))
        }
        .frame(height: 1)
    }
}

private struct Pose: ViewModifier {
    var y = 0.0
    var scale = 1.0
    var turn = 0.0
    var opacity = 1.0

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(turn))
            .scaleEffect(scale)
            .offset(y: y)
            .opacity(opacity)
    }
}

private struct NextArrow: View {
    let scale: Double
    let still: Bool
    @State private var shown = false

    var body: some View {
        TimelineView(.animation(paused: still)) { timeline in
            Canvas { ctx, size in
                let nudge = still ? 0 : 3 * wave(timeline.date.timeIntervalSinceReferenceDate, 0.8)
                ctx.moved(size.width / 2 + nudge, size.height / 2, rotate: -88.64, scale: scale)
                    .moved(-15.97, -11.13)
                    .fill(nextArrow, orange)
            }
        }
        .frame(width: 40 * scale, height: 44 * scale)
        .scaleEffect(shown ? 1 : 0)
        .opacity(shown ? 1 : 0)
        .offset(x: -41.5 * scale, y: -23.8 * scale)
        .onAppear {
            withAnimation(.interpolatingSpring(stiffness: 520, damping: 18)) { shown = true }
        }
    }
}
