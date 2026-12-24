import SwiftUI

/// On the shelf: the newest ten pictures.
struct MonthCard: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let newest = Batch.all.last {
            Button { desk.showsMonths = true } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("New pictures").font(.strong(15))
                        Text(newest.theme).font(.title(24)).lineLimit(1).minimumScaleFactor(0.5)
                    }
                    Spacer(minLength: 0)
                    SmallPictures(pictures: newest.pictures.prefix(textSize.isAccessibilitySize ? 1 : 2), edge: 62)
                }
                .foregroundStyle(Color.ink)
                .padding(.leading, 20).padding(.trailing, 14).padding(.vertical, 9)
                .background(Color.plates[1], in: .rect(cornerRadius: 24))
                .contentShape(.rect(cornerRadius: 24))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("New pictures: \(String(localized: newest.theme))")
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// Every set of ten that came with an update, the newest first. It only shows pictures that are in this version.
struct MonthsPage: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text("New every month").font(.title(36)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("xmark", "Close", fill: .mist, tint: .leaf) { dismiss() }
                }
                Text("Every month an app update brings 10 new pictures. They are part of \(Facts.plan).").font(.plain())
                ForEach(Batch.all.reversed()) { batch in
                    Text(batch.theme).font(.bold(20)).lineLimit(1).minimumScaleFactor(0.5).padding(.top, 6).accessibilityAddTraits(.isHeader)
                    PictureGrid(pictures: batch.pictures, choose: desk.chooseAfterClosing)
                }
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.ink)
        .background(Color.white.ignoresSafeArea())
    }
}

private struct SmallPictures: View {
    let pictures: ArraySlice<Picture>
    let edge: CGFloat

    var body: some View {
        HStack(spacing: 4) { ForEach(pictures) { One(picture: $0).frame(width: edge, height: edge) } }.accessibilityHidden(true)
    }

    private struct One: View {
        let picture: Picture
        @State private var image: UIImage?
        var body: some View {
            Group { if let image { Image(uiImage: image).resizable().scaledToFit() } else { Color.clear } }
                .task(id: picture.id) { image = await PictureLoader.thumbnail(of: picture) }
        }
    }
}
