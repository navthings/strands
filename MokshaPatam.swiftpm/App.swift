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
        .defaultSize(width: 1200, height: 860) // for mac
    }
}

enum Screen { case intro, game, credits }

struct ContentView: View {
    // "-test eat", "ladder" or "end" jumps into the game, like ?test= on the web
    private let test = UserDefaults.standard.string(forKey: "test")
    @State private var screen = Screen.intro
    @State private var name = ""

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Dots()
                Group {
                    switch test == nil ? screen : .game {
                    case .intro: DialogView(name: $name, open: open)
                    case .game: GameView(name: name, test: test, open: open)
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
    let name: String, test: String?, open: (Screen) -> Void
    @State private var game = Game()
    @State private var ended = false

    var body: some View {
        ZStack {
            if UserDefaults.standard.bool(forKey: "table") { TableView(game: game) } else { BoardView(game: game).disabled(ended).accessibilityHidden(ended) }
            if ended { EndingView(name: name, climbed: game.climbed, fell: game.fell) { open(.credits) } }
        }
        .ignoresSafeArea()
        .task {
            game.onEnd = { ended = true }
            await game.start(test: test)
        }
    }
}

// in case someone makes the window tall
struct Sideways: View {
    let width: Double
    @State private var started = Date.now
    var body: some View {
        let u = min(width * 0.94 / 974, 1.2)
        ZStack {
            Dots()
            WobblyBox(words: Words(onMac ? "make the window wider to play pls :)" : "go landscape to play pls :)", size: 40 * u, width: 688 * u, stagger: 0.12, pauses: true), u: u, started: started)
        }
        .contentShape(.rect)
        .onTapGesture {} // nothing underneath gets tapped
    }
}

// soft dotted paper, like a rhodia notebook
struct Dots: View {
    var body: some View {
        Canvas { ctx, size in
            let gap = 19.0, across = (size.width / 2 / gap).rounded(.up), down = (size.height / 2 / gap).rounded(.up)
            for x in stride(from: -across, through: across, by: 1) {
                for y in stride(from: -down, through: down, by: 1) {
                    ctx.dot(size.width / 2 + x * gap, size.height / 2 + y * gap, 1.1, 0xE6DDC9)
                }
            }
        }
        .background(Color(paper))
        .ignoresSafeArea()
    }
}
