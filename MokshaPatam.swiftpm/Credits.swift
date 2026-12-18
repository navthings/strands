import SwiftUI

private struct Credit {
    var name: String
    var link: String?
    var why: String
}

private let credits = [
    Credit(name: "hackclub/fallen", link: "https://github.com/hackclub/fallen", why: "the dialog box design and code this is ported from"),
    Credit(name: "threads", link: "https://www.threads.com/", why: "where i found it"),
    Credit(name: "cute & cozy ui sfx", link: "https://www.youtube.com/watch?v=y7xV1ktqjxY", why: "the click and pop sounds"),
    Credit(name: "the 72-square board", why: "the traditional vaishnava gyan chaupar layout, as recorded in harish johari's leela (1975)"),
    Credit(name: "gyan chaupar photo", link: "https://commons.wikimedia.org/wiki/File:Gyan_chaupar.JPG", why: "by nomu420 on wikimedia commons, cc by-sa 3.0. a jain board at the national museum, new delhi"),
    Credit(name: "phosphor icons", link: "https://phosphoricons.com", why: "the little pictures on the squares"),
    Credit(name: "font awesome", link: "https://fontawesome.com", why: "the om and dharma wheel pictures"),
    Credit(name: "jua", link: "https://fonts.google.com/specimen/Jua", why: "the font, by woowahan brothers"),
]

struct CreditsView: View {
    let open: (Screen) -> Void

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("credits")
                        .font(.jua(40))
                        .padding(.bottom, 6)
                    ForEach(credits, id: \.name, content: row)
                    Button("← back") { open(.intro) }
                        .buttonStyle(.plain)
                        .font(.jua(14))
                        .foregroundStyle(Color(faded))
                        .padding(.top, 14)
                }
                .foregroundStyle(Color(ink))
                .frame(width: min(440, geo.size.width - 48), alignment: .leading)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func row(_ credit: Credit) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if let link = credit.link, let url = URL(string: link) {
                    Link(destination: url) {
                        Text(credit.name).underline(color: Color(0x9CB9B7))
                    }
                } else {
                    Text(credit.name)
                }
            }
            .font(.jua(18))
            Text(credit.why)
                .font(.jua(15))
                .foregroundStyle(Color(0x8C7B62))
                .lineSpacing(2)
        }
    }
}
