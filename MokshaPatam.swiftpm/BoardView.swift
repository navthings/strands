import SwiftUI

struct BoardView: View {
    let game: Game
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width, (geo.size.height - 50) * 1.379) / page.width
            let left = (geo.size.width - page.width * scale) / 2
            let top = (geo.size.height - page.height * scale - 17) / 2

            TimelineView(.animation) { timeline in
                Canvas { ctx, _ in
                    let time = still ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    game.tick(timeline.date)
                    game.draw(ctx.moved(left, top, scale: scale), time)
                }
            }
            .onChange(of: scale * displayScale, initial: true) {
                game.takePicture(scale * displayScale)
            }
            .modifier(BoardTaps(game: game) { touch in
                CGPoint(x: (touch.x - left) / scale, y: (touch.y - top) / scale)
            })
        }
        .accessibilityElement()
        .accessibilityLabel("Paper-cut board with sleeping snakes")
    }
}

struct BoardTaps: ViewModifier {
    let game: Game
    let toPage: (CGPoint) -> CGPoint?
    @State private var pressed = false

    func body(content: Content) -> some View {
        content
            .gesture(DragGesture(minimumDistance: 0).onChanged(press).onEnded(release))
            .background { ContinueKeys(action: throwShells) }
    }

    private func press(_ touch: DragGesture.Value) {
        if !pressed, onMat(touch.startLocation) { game.squish() }
        pressed = true
    }

    private func release(_ touch: DragGesture.Value) {
        pressed = false
        if hypot(touch.translation.width, touch.translation.height) > 20 { return }
        if onMat(touch.location) {
            Task { await game.play() }
        } else if let point = toPage(touch.location), let square = square(at: point) {
            game.showTip(square)
        }
    }

    private func throwShells() {
        game.squish()
        Task { await game.play() }
    }

    private func onMat(_ touch: CGPoint) -> Bool {
        guard let point = toPage(touch) else { return false }
        return matBox.contains(point)
    }
}

// keys
struct ContinueKeys: View {
    let action: () -> Void

    var body: some View {
        Group {
            Button("continue", action: action).keyboardShortcut(.space, modifiers: [])
            Button("continue", action: action).keyboardShortcut(.return, modifiers: [])
        }
        .opacity(0)
    }
}
