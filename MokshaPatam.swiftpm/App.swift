import SwiftUI

@main
struct MokshaPatam: App {
    init() {
        if let font = Bundle.main.url(forResource: "Jua-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
        }
        .defaultSize(width: 1200, height: 860)
    }
}

let onMac = ProcessInfo.processInfo.isiOSAppOnMac || ProcessInfo.processInfo.isMacCatalystApp

enum Screen {
    case intro, game, table, credits
}

struct ContentView: View {
    @State private var screen: Screen
    @State private var name = ""
    private let test = UserDefaults.standard.string(forKey: "test")

    init() {
        let onTable = UserDefaults.standard.bool(forKey: "table")
        screen = test == nil ? .intro : onTable ? .table : .game
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Dots()
                Group {
                    switch screen {
                    case .intro: DialogView(name: $name, open: open)
                    case .game: GameView(name: name, test: test, onTable: false, open: open)
                    case .table: GameView(name: name, test: test, onTable: true, open: open)
                    case .credits: CreditsView(open: open)
                    }
                }
                .transition(.opacity)
                if geo.size.height > geo.size.width { Sideways(width: geo.size.width) }
            }
        }
    }

    private func open(_ next: Screen) {
        withAnimation(.easeInOut(duration: 0.25)) { screen = next }
    }
}

struct GameView: View {
    let name: String
    let test: String?
    @State var onTable: Bool
    let open: (Screen) -> Void

    @State private var game = Game()
    @State private var ended = false
    @State private var flooded = false

    var body: some View {
        ZStack {
            Group {
                if flooded {
                    Color(ink)
                } else if onTable {
                    TableView(game: game, start: start, playOnScreen: { onTable = false })
                } else {
                    BoardView(game: game).onAppear(perform: start)
                }
            }
            .disabled(ended)
            .accessibilityHidden(ended)

            if ended {
                EndingView(name: name, climbed: game.climbed, fell: game.fell, openCredits: { open(.credits) })
            }
        }
        .ignoresSafeArea()
    }

    private func start() {
        if game.started { return }
        game.started = true
        game.onEnd = {
            ended = true
            game.after(3000) { flooded = true }
        }
        Task { await game.start(test: test) }
    }
}

struct Sideways: View {
    let width: Double
    @State private var started = Date.now

    private var message: String {
        onMac ? "make the window wider to play pls :)" : "go landscape to play pls :)"
    }

    var body: some View {
        let scale = min(width * 0.94 / 974, 1.2)
        ZStack {
            Dots()
            WobblyBox(words: Words(message, size: 40 * scale, width: 688 * scale, stagger: 0.12, pauses: true), scale: scale, started: started)
        }
        .contentShape(.rect)
        .onTapGesture {}
    }
}

struct Dots: View {
    private let gap = 19.0

    var body: some View {
        Canvas { ctx, size in
            let middle = ctx.moved(size.width / 2, size.height / 2)
            let columns = Int((size.width / 2 / gap).rounded(.up))
            let rows = Int((size.height / 2 / gap).rounded(.up))
            for column in -columns...columns {
                for row in -rows...rows {
                    middle.dot(Double(column) * gap, Double(row) * gap, 1.1, 0xE6DDC9)
                }
            }
        }
        .background(Color(paper))
        .ignoresSafeArea()
    }
}
