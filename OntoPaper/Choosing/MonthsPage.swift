import SwiftUI

/// On the shelf: what is new this month, or what comes next.
struct MonthCard: View {
    @Environment(Desk.self) private var desk

    var body: some View {
        if let batch = Batch.new(on: desk.today) ?? Batch.coming(after: desk.today).first {
            let isOut = batch.starts <= desk.today, theme = String(localized: batch.theme)
            Button { desk.showsMonths = true } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        (isOut ? Text("New this month") : Text("Coming \(batch.date)")).font(.strong(15))
                        Text(batch.theme).font(.title(24)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                    SmallPictures(pictures: batch.pictures.prefix(2), edge: 62)
                }
                .foregroundStyle(Color.ink)
                .padding(.leading, 20).padding(.trailing, 14).padding(.vertical, 9)
                .background(Color.plates[1], in: .rect(cornerRadius: 24))
                .contentShape(.rect(cornerRadius: 24))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isOut ? Text("New this month: \(theme)") : Text("Coming \(batch.date): \(theme)"))
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// Ten pictures join on the first of every month. This shows this month's, and says which come next and when.
struct MonthsPage: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let new = Batch.new(on: desk.today), coming = Batch.coming(after: desk.today)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text("New every month").font(.title(36)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("xmark", "Close", fill: .mist, tint: .leaf) { dismiss() }
                }
                Text("10 pictures join the shelf on the first of every month. They are part of \(Facts.plan).").font(.plain())
                if let new {
                    heading("New this month: \(String(localized: new.theme))")
                    PictureGrid(pictures: new.pictures, choose: desk.chooseAfterClosing)
                }
                if !coming.isEmpty {
                    heading("Coming")
                    VStack(spacing: 9) { ForEach(coming) { row($0) } }
                }
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.ink)
        .background(Color.white.ignoresSafeArea())
    }

    private func heading(_ text: Words) -> some View {
        Text(text).font(.bold(20)).fixedSize(horizontal: false, vertical: true).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }

    private func row(_ batch: Batch) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(batch.date).font(.strong(15))
                Text(batch.theme).font(.title(22)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            SmallPictures(pictures: batch.pictures.prefix(2), edge: 72)
        }
        .padding(.leading, 18).padding(.trailing, 12).padding(.vertical, 10)
        .background(Color.plates[(batch.id + 1) % Color.plates.count], in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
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
