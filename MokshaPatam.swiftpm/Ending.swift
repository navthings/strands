import SwiftUI

struct EndingView: View {
    let name: String
    let climbed: [String]
    let fell: [String]
    let openCredits: () -> Void

    @State private var current = -1
    @State private var started = Date.distantFuture
    @State private var ready = false
    @State private var flooded = false
    @State private var floating = false
    @State private var showPhoto = false
    @State private var showHint = false
    @Environment(\.accessibilityReduceMotion) private var still

    private struct Line {
        var text: String
        var photo = false
    }

    private var lines: [Line] {
        let fall = snakes.reduce(0) { $0 + $1.key - $1.value }
        let climb = ladders.reduce(0) { $0 + $1.value - $1.key }
        var lines = [
            Line(text: "moksha."),
            Line(text: "liberation. the end of being born again and again"),
            Line(text: "in moksha patam, every ladder was a virtue"),
            Line(text: "and every snake was a vice"),
        ]
        if !climbed.isEmpty { lines.append(Line(text: "you climbed through \(list(climbed))")) }
        if !fell.isEmpty { lines.append(Line(text: "and \(list(fell)) pulled you down")) }
        lines += [
            Line(text: "here the snakes drop you \(fall) squares. the ladders lift you \(climb)"),
            Line(text: "being good was meant to be the harder climb"),
            Line(text: "people in india played this for hundreds of years", photo: true),
            Line(text: "in the 1890s it went to england with the british", photo: true),
            Line(text: "the indian virtues and vices were swapped for victorian ones", photo: true),
            Line(text: "now it's mostly a race game, and most people don't know where it came from"),
            Line(text: "i made this so more people know where snakes and ladders began"),
            Line(text: "next time someone plays snakes and ladders, tell them about moksha patam"),
            Line(text: name.isEmpty ? "thanks for playing" : "thanks for playing, \(name)"),
        ]
        return lines
    }

    private var onLastLine: Bool {
        current == lines.count - 1
    }

    private func list(_ things: [String]) -> String {
        if things.count < 2 { return things.first ?? "" }
        return things.dropLast().joined(separator: ", ") + " and " + things.last!
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let textSize = showPhoto ? min(36, max(22, width * 0.032)) : min(52, max(28, width * 0.046))

            ZStack {
                if flooded { Color(ink) } else { Flood() }
                VStack(spacing: 24) {
                    if showPhoto { photo(height: min(height * 0.46, 460)) }
                    if current >= 0 { sentence(size: textSize, width: min(780, width * 0.86)) }
                }
                hint.padding(.bottom, 28 + geo.safeAreaInsets.bottom)
            }
            .frame(width: width, height: height)
        }
        .contentShape(.rect)
        .onTapGesture(perform: next)
        .background { ContinueKeys(action: next) }
        .task {
            try? await Task.sleep(for: .milliseconds(2400))
            flooded = true
            ready = true
            next()
        }
    }

    private func sentence(size: Double, width: Double) -> some View {
        let text = lines[current].text
        let words = Words(text, size: size, width: width, stagger: 0.11, pauses: false)
        return TimelineView(.animation) { timeline in
            Canvas { ctx, box in
                let since = still ? 99 : timeline.date.timeIntervalSince(started)
                words.draw(ctx.moved(box.width / 2, box.height / 2), since: since, time: 0, fade: 0, length: 0.45, glow: false)
            }
            .padding(-40)
        }
        .frame(width: width, height: size * 1.3 * Double(words.lines))
        .frame(minHeight: showPhoto ? size * 2.6 : 0, alignment: .top)
        .offset(y: floating ? -14 : 0)
        .opacity(floating ? 0 : 1)
        .accessibilityElement()
        .accessibilityLabel(text)
    }

    private func photo(height: Double) -> some View {
        VStack(spacing: 14) {
            if let image = UIImage(named: "gyan-chaupar.jpg") {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(height: height)
                    .clipShape(.rect(cornerRadius: 8, style: .circular))
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
                    .rotationEffect(.degrees(-1.5))
                    .accessibilityLabel("a painted jain gyan chaupar board")
            }
            Text("jain gyan chaupar, 19th century · national museum, new delhi")
                .font(.jua(13))
                .foregroundStyle(Color(faded))
        }
        .transition(.asymmetric(
            insertion: .modifier(active: Slide(y: 16, scale: 0.96, opacity: 0), identity: Slide()),
            removal: .modifier(active: Slide(y: -10, opacity: 0), identity: Slide())
        ))
    }

    private var hint: some View {
        Group {
            if onLastLine {
                Button("credits", action: openCredits)
                    .buttonStyle(.plain)
                    .contentShape(Rectangle().inset(by: -16))
            } else {
                Text("tap to continue")
            }
        }
        .font(.jua(15))
        .foregroundStyle(Color(faded))
        .opacity(showHint ? 1 : 0)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    // flow
    private func next() {
        if !ready || onLastLine { return }
        ready = false
        let line = lines[current + 1]
        let first = current < 0
        withAnimation(.easeInOut(duration: 0.6)) { showHint = false }
        withAnimation(.easeIn(duration: 0.26)) { floating = !first }

        Task {
            if !first { try? await Task.sleep(for: .milliseconds(260)) }
            await changePhoto(line.photo)
            showNextLine()
            let words = line.text.split(separator: " ").count
            try? await Task.sleep(for: .milliseconds(words * 110 + 500))
            ready = true
            if first || onLastLine {
                withAnimation(.easeInOut(duration: 0.6)) { showHint = true }
            }
        }
    }

    private func changePhoto(_ wanted: Bool) async {
        if wanted, !showPhoto {
            withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.7)) { showPhoto = true }
        } else if !wanted, showPhoto {
            withAnimation(.easeOut(duration: 0.4)) { showPhoto = false }
            try? await Task.sleep(for: .milliseconds(400))
        }
    }

    private func showNextLine() {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            current += 1
            floating = false
            started = .now
        }
    }
}

private struct Flood: View {
    @State private var started = Date.now

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let time = timeline.date.timeIntervalSince(started)
                let level = mix(size.height + 60, -90, easeInOut(clamp(time / 2.4)))
                ctx.fill(water(size, level: level - 34, time, offset: 1.7), 0x55423A)
                ctx.fill(water(size, level: level, time, offset: 0), ink)
            }
        }
    }

    private func water(_ size: CGSize, level: Double, _ time: Double, offset: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for x in stride(from: 0, through: size.width + 20, by: 20) {
            let big = sin(x / 90 + time * 2.2 + offset) * 16
            let small = sin(x / 37 - time * 3.1 + offset) * 6
            path.addLine(to: CGPoint(x: x, y: level + big + small))
        }
        path.addLine(to: CGPoint(x: size.width + 20, y: size.height))
        return path
    }
}

private struct Slide: ViewModifier {
    var y = 0.0
    var scale = 1.0
    var opacity = 1.0

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .offset(y: y)
            .opacity(opacity)
    }
}
