import RealityKit
import SwiftUI

struct TableView: View {
    let game: Game
    let start: () -> Void
    let playOnScreen: () -> Void

    @State private var table: Table?
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            if let table {
                CameraView(view: table.view)
                touchArea(table)
                if table.stage == .looking {
                    Searching(still: still).allowsHitTesting(false).transition(.opacity)
                }
                if let message = message(table) { note(message) }
                button(table)
            } else {
                note("waking up the camera...")
            }
        }
        .animation(.easeInOut(duration: 0.3), value: table?.stage)
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            let table = Table(game)
            self.table = table
            await table.start(still: still)
        }
        .onDisappear { table?.stop() }
    }

    @ViewBuilder private func touchArea(_ table: Table) -> some View {
        let area = Color.clear.contentShape(.rect)
        if table.stage == .placed {
            area.modifier(BoardTaps(game: game, toPage: table.toPage))
        } else {
            area.onTapGesture {
                if table.place() { start() }
            }
        }
    }

    private func button(_ table: Table) -> some View {
        Group {
            if table.stage == .placed {
                Button(action: table.move) { PaperTag(text: "move it") }
            } else if !game.started {
                Button(action: playOnScreen) { PaperTag(text: "play on screen") }
            }
        }
        .buttonStyle(.plain)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func message(_ table: Table) -> String? {
        switch table.stage {
        case .looking: "point me at your table and slide me side to side"
        case .found: table.ready ? "tap to put the board down" : "cutting out the paper..."
        case .placed: nil
        case .blocked: "the camera's off so i can't see your table. you can turn it on in settings"
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.jua(24))
            .foregroundStyle(Color(cream))
            .padding(.horizontal, 24)
            .padding(.vertical, 14.4)
            .background(Color(ink), in: .rect(cornerRadius: 16.8, style: .circular))
            .allowsHitTesting(false)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 48)
    }
}

private struct CameraView: UIViewRepresentable {
    let view: ARView

    func makeUIView(context: Context) -> ARView { view }
    func updateUIView(_ view: ARView, context: Context) {}
}

private struct PaperTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.jua(14))
            .foregroundStyle(Color(0x6B5A4C))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background { scrap }
            .rotationEffect(.degrees(-2))
            .padding(12)
            .contentShape(.rect)
    }

    private var scrap: some View {
        Canvas { ctx, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
            let shape = Path(torn: box, steps: 5, wonk: 3, seed: 5)
            ctx.moved(1, 2).fill(shape, ink, 0.25)
            ctx.fill(shape, cream)
        }
    }
}

// searching
private struct Searching: View {
    let still: Bool

    var body: some View {
        TimelineView(.animation(paused: still)) { timeline in
            Canvas { ctx, size in
                let way = still ? 0 : sin(timeline.date.timeIntervalSinceReferenceDate * 1.7)
                let middle = ctx.moved(size.width / 2, size.height / 2, scale: 1.25)
                drawTable(middle)
                drawDots(middle, ipadX: way * 75)
                drawIpad(middle.moved(way * 75, -64, rotate: way * 7))
            }
        }
        .frame(width: 560, height: 360)
    }

    private func drawTable(_ ctx: GraphicsContext) {
        var legs = Path()
        legs.line(-116, 80, -112.5, 122)
        legs.line(114, 80, 110.6, 122)
        let top = Path(polygon: [CGPoint(x: -92, y: 22), CGPoint(x: 88, y: 20), CGPoint(x: 132, y: 78), CGPoint(x: -134, y: 80)])
        for shape in [legs.outlined(13), top] {
            ctx.moved(3, 5).stroke(shape, ink, 12, 0.25)
            ctx.stroke(shape, 0xFFF8EA, 12)
            ctx.fill(shape, 0x9A6B45)
        }
    }

    private func drawDots(_ ctx: GraphicsContext, ipadX: Double) {
        for row in 0..<3 {
            for column in -4...4 {
                let x = Double(column) * (21 + Double(row) * 4.5)
                let near = max(0, 1 - abs(x - ipadX) / 62)
                ctx.dot(x, 34 + Double(row) * 16, 1.6 + near * 2, 0xF0C56B, 0.3 + near * 0.7)
            }
        }
    }

    private func drawIpad(_ ctx: GraphicsContext) {
        let edge = Path(box: CGRect(x: -56, y: -40, width: 112, height: 80), corner: 10)
        let screen = Path(box: CGRect(x: -49, y: -33, width: 98, height: 66), corner: 4)
        ctx.moved(3, 5).stroke(edge, ink, 8, 0.25)
        ctx.stroke(edge, 0xFFF8EA, 8)
        ctx.fill(edge, ink)
        ctx.fill(screen, 0xA9C9BD)
        drawLotus(ctx.moved(0, 2, scale: 0.62), .ok, 0, open: false)
    }
}
