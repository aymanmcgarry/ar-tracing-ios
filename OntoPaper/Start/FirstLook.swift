import SwiftUI

struct FirstLook: View {
    @Environment(Desk.self) private var desk

    var body: some View {
        FullPage { VStack(alignment: .leading, spacing: 0) {
            HalfAndHalf(lines: Art.amaryllisLines, picture: Art.amaryllis, color: .white, cut: 0.44)
                .neverMirrored()
                .frame(maxWidth: .infinity, minHeight: 200, idealHeight: 200, maxHeight: .infinity)
                .padding(.horizontal, 24).padding(.top, 12)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                Text("Trace it onto paper").font(.title(46)).lineSpacing(-4).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick one of 24 free pictures, look through your phone and follow the lines. No account.").font(.plain()).foregroundStyle(Color.pale)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Choose a picture", action: desk.leaveWelcome).buttonStyle(.pill).padding(.top, 8)
            }
            .padding(.horizontal, 28).padding(.bottom, 16)
        } }
        .foregroundStyle(.white)
        .background(Color.leaf.ignoresSafeArea())
    }
}

/// Pictures the screens themselves use.
enum Art {
    static let amaryllis = plate("amaryllis")
    static let amaryllisLines = file("amaryllis-lines").renderingMode(.template)
    static let stand = file("stand")

    static func plate(_ id: String) -> Image {
        Catalog.picture(id).flatMap { PictureLoader.image(at: $0.file) }.map { Image(uiImage: UIImage(cgImage: $0)) } ?? Image(systemName: "photo")
    }

    private static func file(_ name: String) -> Image {
        Bundle.main.url(forResource: name, withExtension: "webp").flatMap { PictureLoader.image(at: $0) }
            .map { Image(uiImage: UIImage(cgImage: $0)) } ?? Image(systemName: "photo")
    }
}
