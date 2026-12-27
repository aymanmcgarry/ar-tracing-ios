import PhotosUI
import SwiftUI

struct PictureShelf: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var group = Picture.Group.flowers
    @State private var picked: PhotosPickerItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Pictures").font(.title(38)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("slider.horizontal.3", "Settings", fill: .mist, tint: .leaf) { desk.showsChoices = true }
                }
                if !desk.drafts.cards.isEmpty { keepGoing }
                myPhoto
                MonthCard()
                tabs
                grid
            }
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.ink)
        .background(Color.white.ignoresSafeArea())
        .overlay { if desk.isLoadingPhoto { LoadingPhoto() } }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task { await desk.choose(photo: try? await item.loadTransferable(type: Data.self)) }
        }
    }

    // MARK: Unfinished drawings

    private var keepGoing: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Keep going").font(.bold(18)).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(desk.drafts.cards) { card in DraftCard(card: card).containerRelativeFrame(.horizontal) }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    // MARK: Own photo

    @ViewBuilder private var myPhoto: some View {
        #if targetEnvironment(simulator)
        if let path = ProcessInfo.processInfo.environment["DEMO_PHOTO"], !path.isEmpty {
            Button { Task { await desk.choose(photo: demoData(path)) } } label: { photoCard }.buttonStyle(.plain).accessibilityIdentifier("myPhoto")
        } else { photoPicker }
        #else
        photoPicker
        #endif
    }

    #if targetEnvironment(simulator)
    private static var demoCount: UInt8 = 0
    /// Each tap stands for a different photo, so the free limit can be tested.
    private func demoData(_ path: String) -> Data? {
        Self.demoCount += 1
        return (try? Data(contentsOf: URL(filePath: path))).map { $0 + [Self.demoCount] }
    }
    #endif

    private var photoPicker: some View {
        // Always the photo as it is, so that picking it again gives the same bytes and doesn't count twice.
        PhotosPicker(selection: $picked, matching: .images, preferredItemEncoding: .current) { photoCard }
            .buttonStyle(.plain).accessibilityIdentifier("myPhoto")
    }

    private var photoCard: some View {
        ZStack(alignment: .leading) {
            Color.hot
            // The largest letters need the whole card.
            if !textSize.isAccessibilitySize {
                Art.catbird.resizable().scaledToFit().frame(height: 168).frame(maxWidth: .infinity, alignment: .trailing).offset(x: 6, y: 26)
                    // From right to left, the bird sits on the other side and still looks at the words.
                    .neverMirrored().flipsForRightToLeftLayoutDirection(true)
                    .frame(height: 112).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Use my photo").font(.title(27))
                if !desk.unlock.isOpen {
                    (desk.allowance.left > 0 ? Text("\(desk.allowance.used.count) left for free") : Text("Free photos used")).font(.strong(16))
                }
            }
            .padding(.leading, 20).padding(.vertical, 14)
        }
        .foregroundStyle(.white)
        .frame(minHeight: 112)
        .clipShape(.rect(cornerRadius: 24))
        .contentShape(.rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Built-in pictures

    /// Butterflies and mushrooms only get a tab once an update brings their pictures.
    private var groups: [Picture.Group] {
        let filled = Set(Catalog.all.map(\.group))
        return Picture.Group.allCases.filter(filled.contains)
    }

    private var tabs: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 22) {
                ForEach(groups) { item in
                    Button { withAnimation(.snappy(duration: 0.25)) { group = item } } label: {
                        Text(item.name).font(.bold(16)).foregroundStyle(item == group ? Color.ink : .quiet)
                            .frame(minWidth: 44, minHeight: 44)
                            .overlay(alignment: .bottom) { Capsule().fill(item == group ? Color.hot : .clear).frame(height: 3) }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item == group ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollIndicators(.hidden)
    }

    private var grid: some View {
        PictureGrid(pictures: Catalog.all.filter { $0.group == group }, choose: desk.choose)
            .id(group)
            .transition(.opacity)
    }
}

/// Two uneven columns, like pictures pinned to a wall.
struct PictureGrid: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dynamicTypeSize) private var textSize
    let pictures: [Picture]
    let choose: (Picture) -> Void

    var body: some View {
        let numbered = Array(pictures.enumerated())
        HStack(alignment: .top, spacing: 9) {
            ForEach(0..<2, id: \.self) { side in
                LazyVStack(spacing: 9) {
                    ForEach(numbered.filter { $0.offset % 2 == side }, id: \.element.id) { spot, picture in
                        Button { choose(picture) } label: {
                            Plate(picture: picture, color: Color.plates[(spot + spot / 6) % Color.plates.count], isLocked: !picture.free && !desk.unlock.isOpen)
                                .frame(height: (spot == 1 ? 180 : 214) + (textSize.isAccessibilitySize ? 70 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

extension Art { static let catbird = plate("green-catbird") }

struct Plate: View {
    let picture: Picture
    let color: Color
    let isLocked: Bool
    @State private var image: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group { if let image { Image(uiImage: image).resizable().scaledToFit().transition(.opacity) } else { Color.clear } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(picture.title).font(.bold(14)).foregroundStyle(Color.ink).lineLimit(2).minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 10)
        .background(color, in: .rect(cornerRadius: 22))
        .overlay(alignment: .topTrailing) {
            if isLocked {
                Image(systemName: "lock.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.ink)
                    .frame(width: 28, height: 28).background(.white, in: .circle).padding(9)
            }
        }
        .contentShape(.rect(cornerRadius: 22))
        .task { let made = await PictureLoader.thumbnail(of: picture); withAnimation(.easeOut(duration: 0.2)) { image = made } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLocked ? Text("\(picture.title), locked") : Text(picture.title))
        .accessibilityAddTraits(.isButton)
    }
}

private struct DraftCard: View {
    @Environment(Desk.self) private var desk
    let card: Drafts.Card
    @State private var asksToRemove = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button { desk.resume(card.id) } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.title).font(.title(27)).lineLimit(2).minimumScaleFactor(0.7)
                    Text(card.age()).font(.plain(16)).foregroundStyle(Color.pale)
                    Spacer(minLength: 8)
                    Text("Continue").font(.bold(16)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 20).frame(minHeight: 46).background(Color.hot, in: .capsule)
                }
                .padding(.top, 6)
                Spacer(minLength: 0)
                Group { if let preview = card.preview { Image(uiImage: preview).resizable().scaledToFit() } else { Color.clear } }
                    .padding(9).frame(width: textSize.isAccessibilitySize ? 96 : 168, height: textSize.isAccessibilitySize ? 96 : 168).background(Color.cream, in: .rect(cornerRadius: 14))
            }
            .foregroundStyle(.white)
            .padding(14).padding(.leading, 6)
            .frame(minHeight: 196)
            .background(Color.leaf, in: .rect(cornerRadius: 24))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Continue \(card.title)")
        .accessibilityAddTraits(.isButton)
        .overlay(alignment: .topTrailing) {
            Button { asksToRemove = true } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.ink)
                    .frame(width: 28, height: 28).background(.white, in: .circle).frame(width: 44, height: 44).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityLabel("Remove \(card.title)").padding(12)
        }
        .confirmationDialog("Remove this unfinished drawing? Your paper drawing is not affected.", isPresented: $asksToRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { desk.drafts.remove(card.id) }
        }
    }
}

private struct LoadingPhoto: View {
    var body: some View {
        ZStack {
            Color.white.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().controlSize(.large).tint(Color.leaf)
                Text("Finding the lines").font(.bold()).foregroundStyle(Color.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
