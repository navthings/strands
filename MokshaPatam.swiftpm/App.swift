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
    }
}

struct ContentView: View {
    @State private var game = Game()

    var body: some View {
        ZStack {
            Dots()
            BoardView(game: game).task { await game.start(test: UserDefaults.standard.string(forKey: "test")) }
        }
        .ignoresSafeArea()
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
