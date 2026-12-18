import SwiftUI

struct EndingView: View {
    let name: String, climbed: [String], fell: [String], credits: () -> Void

    @State private var born = Date.now
    @State private var flooded = false
    @State private var i = -1
    @State private var started = Date.distantFuture
    @State private var ready = false
    @State private var up = false
    @State private var photo = false
    @State private var hint = false
    @Environment(\.accessibilityReduceMotion) private var still

    private var lines: [(text: String, photo: Bool)] {
        let fall = snakes.reduce(0) { $0 + $1.key - $1.value }, climb = ladders.reduce(0) { $0 + $1.value - $1.key }
        var out = [
            ("moksha.", false),
            ("liberation. the end of being born again and again", false),
            ("in moksha patam, every ladder was a virtue", false),
            ("and every snake was a vice", false),
        ]
        if !climbed.isEmpty { out.append(("you climbed through \(list(climbed))", false)) }
        if !fell.isEmpty { out.append(("and \(list(fell)) pulled you down", false)) }
        return out + [
            ("here the snakes drop you \(fall) squares. the ladders lift you \(climb)", false),
            ("being good was meant to be the harder climb", false),
            ("people in india played this for hundreds of years", true),
            ("in the 1890s it went to england with the british", true),
            ("the indian virtues and vices were swapped for victorian ones", true),
            ("now it's mostly a race game, and most people don't know where it came from", false),
            ("i made this so more people know where snakes and ladders began", false),
            ("next time someone plays snakes and ladders, tell them about moksha patam", false),
            (name.isEmpty ? "thanks for playing" : "thanks for playing, \(name)", false),
        ]
    }
    private func list(_ a: [String]) -> String {
        a.count < 2 ? a.first ?? "" : a.dropLast().joined(separator: ", ") + " and " + a.last!
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                if flooded { Color(ink) } else { flood }
                VStack(spacing: 24) {
                    if photo { picture(min(h * 0.46, 460)).transition(.asymmetric(insertion: .modifier(active: Slide(y: 16, scale: 0.96), identity: Slide()), removal: .modifier(active: Slide(y: -10), identity: Slide()))) }
                    if i >= 0 { words(photo ? min(36, max(22, w * 0.032)) : min(52, max(28, w * 0.046)), min(780, w * 0.86)) }
                }
                Group {
                    if i == lines.count - 1 { Button("credits", action: credits).buttonStyle(.plain).contentShape(Rectangle().inset(by: -16)) } else { Text("tap to continue") }
                }
                .font(.jua(15)).foregroundStyle(Color(faded))
                .opacity(hint ? 1 : 0)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 28 + geo.safeAreaInsets.bottom)
            }
            .frame(width: w, height: h)
        }
        .contentShape(.rect)
        .onTapGesture(perform: next)
        .background {
            Group {
                Button("next", action: next).keyboardShortcut(.space, modifiers: [])
                Button("next", action: next).keyboardShortcut(.return, modifiers: [])
            }
            .opacity(0)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(2400))
            flooded = true
            ready = true
            next()
        }
    }

    // dark water fills the screen from the bottom
    private var flood: some View {
        TimelineView(.animation) { time in
            Canvas { ctx, size in
                let q = clamp(time.date.timeIntervalSince(born) / 2.4), e = q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2
                let level = mix(size.height + 60, -90, e), t = time.date.timeIntervalSince(born)
                for (drop, phase, color) in [(-34.0, 1.7, 0x55423A as UInt32), (0, 0, ink)] {
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: size.height))
                    for x in stride(from: 0, through: size.width + 20, by: 20) {
                        p.addLine(to: CGPoint(x: x, y: level + drop + sin(x / 90 + t * 2.2 + phase) * 16 + sin(x / 37 - t * 3.1 + phase) * 6))
                    }
                    p.addLine(to: CGPoint(x: size.width + 20, y: size.height))
                    ctx.fill(p, color)
                }
            }
        }
    }

    private func words(_ size: Double, _ width: Double) -> some View {
        let words = Words(lines[i].text, size: size, width: width, stagger: 0.11, pauses: false)
        return TimelineView(.animation) { time in
            Canvas { ctx, box in
                words.draw(ctx.moved(box.width / 2, box.height / 2), since: still ? 99 : time.date.timeIntervalSince(started), time: 0, fade: 0, length: 0.45, glow: false)
            }
            .padding(-40) // room to pop
        }
        .frame(width: width, height: size * 1.3 * Double(words.lines))
        .frame(minHeight: photo ? size * 2.6 : 0, alignment: .top)
        .offset(y: up ? -14 : 0)
        .opacity(up ? 0 : 1)
        .accessibilityElement()
        .accessibilityLabel(lines[i].text)
    }

    private func picture(_ height: Double) -> some View {
        VStack(spacing: 14) {
            if let image = UIImage(named: "gyan-chaupar.jpg") {
                Image(uiImage: image).resizable().scaledToFit().frame(height: height)
                    .clipShape(.rect(cornerRadius: 8, style: .circular))
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
                    .rotationEffect(.degrees(-1.5))
                    .accessibilityLabel("a painted jain gyan chaupar board")
            }
            Text("jain gyan chaupar, 19th century · national museum, new delhi").font(.jua(13)).foregroundStyle(Color(faded))
        }
    }

    private func next() {
        if !ready || i == lines.count - 1 { return }
        ready = false
        let first = i < 0, n = i + 1, hidePhoto = photo && !lines[n].photo
        withAnimation(.easeInOut(duration: 0.6)) { hint = false }
        withAnimation(.easeIn(duration: 0.26)) { up = !first }
        Task {
            // the old line floats off, then the new one pops in
            if !first { try? await Task.sleep(for: .milliseconds(260)) }
            if hidePhoto {
                withAnimation(.easeOut(duration: 0.4)) { photo = false }
                try? await Task.sleep(for: .milliseconds(400))
            }
            if lines[n].photo, !photo { withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.7)) { photo = true } }
            var now = Transaction()
            now.disablesAnimations = true
            withTransaction(now) {
                i = n
                up = false
                started = .now
            }
            let count = lines[n].text.split(separator: " ").count
            try? await Task.sleep(for: .milliseconds(count * 110 + 500))
            ready = true
            if n == 0 || n == lines.count - 1 { withAnimation(.easeInOut(duration: 0.6)) { hint = true } }
        }
    }
}

private struct Slide: ViewModifier {
    var y: Double?, scale = 1.0
    func body(content: Content) -> some View { content.scaleEffect(scale).offset(y: y ?? 0).opacity(y == nil ? 1 : 0) }
}
