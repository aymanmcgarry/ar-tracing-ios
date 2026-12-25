import SwiftUI

/// Photo, Shading or Lines, and how much detail.
struct LookScreen: View {
    @Environment(Desk.self) private var desk
    @State private var cut: Double?

    var body: some View {
        if let work = desk.work {
            @Bindable var work = work
            VStack(spacing: 0) {
                HStack {
                    RoundButton("chevron.backward", "Back to pictures", action: desk.backToPictures)
                    Spacer()
                    Text(work.title).font(.bold()).foregroundStyle(Color.ink).lineLimit(1).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("arrow.left.and.right.righttriangle.left.righttriangle.right", "Mirror") { withAnimation(.snappy) { work.look.isFlipped.toggle() } }
                }
                .padding(.horizontal, 20).padding(.top, 6)

                preview(work).neverMirrored().padding(.horizontal, 22).padding(.vertical, 18).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Text(work.title)).accessibilityAddTraits(.isImage)

                Panel {
                    StylePicker(style: $work.look.style)
                    if work.look.style != .photo { Slide(name: "Detail", value: $work.look.detail) }
                    if work.cutOut != nil {
                        Toggle(isOn: $work.look.removesBackground) { Text("Remove background").font(.bold()) }.tint(.hot).frame(minHeight: 44)
                    }
                    Button("Put it on my paper", action: desk.putOnPaper).buttonStyle(.pill).disabled(work.guide == nil).padding(.top, 2)
                }
                // The picture needs the rest of the screen.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .animation(.snappy, value: work.look.style)
            }
            .background(Color.petal.ignoresSafeArea())
            .task(id: work.look) {
                try? await Task.sleep(for: .milliseconds(work.guide == nil ? 0 : 60))
                if !Task.isCancelled { await work.redraw() }
            }
        }
    }

    @ViewBuilder private func preview(_ work: Work) -> some View {
        if let guide = work.guide {
            let split = cut ?? (work.isPhoto ? 1 : 0.52)
            if guide.isStencil {
                HalfAndHalf(lines: Image(uiImage: guide.image), picture: Image(uiImage: UIImage(cgImage: work.base)), color: .ink, cut: split)
                    .scaleEffect(x: work.look.isFlipped ? -1 : 1)
                    .overlay { GeometryReader { space in divider(at: work.look.isFlipped ? 1 - split : split, in: space.size, isFlipped: work.look.isFlipped) } }
            } else {
                GuideView(guide: guide, color: .ink, isFlipped: work.look.isFlipped)
            }
        } else {
            ProgressView().controlSize(.large).tint(Color.leaf)
        }
    }

    /// Drag it to compare the lines with the picture.
    private func divider(at part: Double, in size: CGSize, isFlipped: Bool) -> some View {
        ZStack {
            Rectangle().fill(.white).frame(width: 3)
            Image(systemName: "chevron.left.chevron.right").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink)
                .frame(width: 44, height: 44).background(.white, in: .circle).shadow(color: .black.opacity(0.18), radius: 6, y: 4)
        }
        .frame(width: 44, height: size.height)
        .contentShape(.rect)
        .position(x: size.width * part, y: size.height / 2)
        .gesture(DragGesture(coordinateSpace: .named("compare")).onChanged { drag in
            let part = min(max(drag.location.x / size.width, 0), 1)
            cut = isFlipped ? 1 - part : part
        })
        .coordinateSpace(.named("compare"))
        .accessibilityHidden(true)
    }
}

private struct StylePicker: View {
    @Binding var style: Look.Style
    @Namespace private var space

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Look.Style.allCases) { item in
                Button { withAnimation(.snappy(duration: 0.25)) { style = item } } label: {
                    Text(item.name).font(.bold()).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(item == style ? Color.ink : .white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { if item == style { Capsule().fill(.white).matchedGeometryEffect(id: "pick", in: space) } }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == style ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.black.opacity(0.2), in: .capsule)
    }
}
