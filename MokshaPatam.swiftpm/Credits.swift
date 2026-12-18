import SwiftUI

struct CreditsView: View {
    let open: (Screen) -> Void

    private let credits: [(name: String, link: String?, why: String)] = [
        ("hackclub/fallen", "https://github.com/hackclub/fallen", "the dialog box design and code this is ported from"),
        ("threads", "https://www.threads.com/", "where i found it"),
        ("cute & cozy ui sfx", "https://www.youtube.com/watch?v=y7xV1ktqjxY", "the click and pop sounds"),
        ("the 72-square board", nil, "the traditional vaishnava gyan chaupar layout, as recorded in harish johari's leela (1975)"),
        ("gyan chaupar photo", "https://commons.wikimedia.org/wiki/File:Gyan_chaupar.JPG", "by nomu420 on wikimedia commons, cc by-sa 3.0. a jain board at the national museum, new delhi"),
        ("phosphor icons", "https://phosphoricons.com", "the little pictures on the squares"),
        ("font awesome", "https://fontawesome.com", "the om and dharma wheel pictures"),
        ("jua", "https://fonts.google.com/specimen/Jua", "the font, by woowahan brothers"),
    ]

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("credits").font(.jua(40)).padding(.bottom, 6)
                    ForEach(credits, id: \.name) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            if let link = c.link, let url = URL(string: link) {
                                Link(destination: url) { Text(c.name).underline(color: Color(0x9CB9B7)) }
                            } else {
                                Text(c.name)
                            }
                            Text(c.why).font(.jua(15)).foregroundStyle(Color(0x8C7B62)).lineSpacing(2)
                        }
                        .font(.jua(18))
                    }
                    Button("← back") { open(.intro) }
                        .buttonStyle(.plain).font(.jua(14)).foregroundStyle(Color(faded)).padding(.top, 14)
                }
                .foregroundStyle(Color(ink))
                .frame(width: min(440, geo.size.width - 48), alignment: .leading)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
