import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let leaf = Color(hex: 0x0A4A35)
    static let hot = Color(hex: 0xFF3B2E)
    static let petal = Color(hex: 0xFFC2CE)
    static let ink = Color(hex: 0x0C2B20)
    static let mist = Color(hex: 0xE9F3EE)
    static let pale = Color(hex: 0xCDE8DA)
    static let cream = Color(hex: 0xF7F4EE)
    /// Quiet text on white. Dark enough to read easily.
    static let quiet = Color(hex: 0x4F6E61)
    static let plates: [Color] = [Color(hex: 0xFFD3DA), Color(hex: 0xFFE3A3), Color(hex: 0xD4E4FF), Color(hex: 0xBFE7D3), Color(hex: 0xFFE9E0), Color(hex: 0xF9CFE4)]
}

extension Font {
    static func title(_ size: CGFloat) -> Font { .custom(titleName, size: size, relativeTo: .largeTitle) }
    /// Gloock and Figtree only have Latin letters. Apple fills in the others, but in a plain style, so titles name a stronger one that every iPhone has.
    private static let titleName = switch Facts.language {
    case "ja": "HiraMinProN-W6"
    case "ko": "AppleSDGothicNeo-Bold"
    case "zh-Hant": "PingFangTC-Semibold"
    case "ar": "GeezaPro-Bold"
    default: "Gloock-Regular"
    }
    /// Prices have Latin digits in Arabic too, and the Arabic title font sets them badly.
    static func price(_ size: CGFloat) -> Font { Facts.language == "ar" ? .custom("Gloock-Regular", size: size, relativeTo: .largeTitle) : title(size) }
    static func plain(_ size: CGFloat = 17) -> Font { .custom("Figtree-Medium", size: size, relativeTo: .body) }
    static func strong(_ size: CGFloat = 17) -> Font { .custom("Figtree-SemiBold", size: size, relativeTo: .body) }
    static func bold(_ size: CGFloat = 17) -> Font { .custom("Figtree-Bold", size: size, relativeTo: .body) }
}

/// Wide pill button. Red is the one main action on a screen.
struct PillStyle: ButtonStyle {
    var fill = Color.hot
    var text = Color.white
    var height: CGFloat = 58
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bold(height < 58 ? 16 : 18))
            .foregroundStyle(text)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(fill, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    /// Since iPadOS 26 the app runs in a window there, and Apple's window buttons lie over its top left corner.
    /// Everything but the backgrounds starts below them.
    func belowWindowButtons() -> some View { safeAreaPadding(.top, windowButtonsHeight) }

    /// For paper, pictures and what lies on them. They stay as they are in languages that run from right to left.
    func neverMirrored() -> some View { environment(\.layoutDirection, .leftToRight) }
}

@MainActor private let windowButtonsHeight: CGFloat = {
    // An app made for the iPhone is told that it runs on one, so only the model says iPad.
    guard #available(iOS 26, *), UIDevice.current.model.hasPrefix("iPad") else { return 0 }
    return 36
}()

extension ButtonStyle where Self == PillStyle {
    static var pill: PillStyle { PillStyle() }
    static func pill(_ fill: Color, _ text: Color, height: CGFloat = 58) -> PillStyle { PillStyle(fill: fill, text: text, height: height) }
}

/// Round icon button, 44 points, with a spoken name.
struct RoundButton: View {
    let icon: String
    let name: Words
    var fill = Color.white
    var tint = Color.ink
    let action: () -> Void

    init(_ icon: String, _ name: Words, fill: Color = .white, tint: Color = .ink, action: @escaping () -> Void) {
        (self.icon, self.name, self.fill, self.tint, self.action) = (icon, name, fill, tint, action)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 44, height: 44).background(fill, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(name))
    }
}

struct Slide: View {
    let name: Words
    @Binding var value: Double
    var range = 0.0...1.0

    var body: some View {
        HStack(spacing: 22) {
            Text(name).font(.bold()).fixedSize()
            GeometryReader { space in
                let part = (value - range.lowerBound) / (range.upperBound - range.lowerBound), travel = space.size.width - 28
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.27)).frame(height: 6)
                    Capsule().fill(Color.hot).frame(width: 14 + travel * part, height: 6)
                    Circle().fill(.white).frame(width: 28, height: 28).shadow(color: .black.opacity(0.25), radius: 3, y: 2).offset(x: travel * part)
                }
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let part = min(max((drag.location.x - 14) / travel, 0), 1)
                    value = range.lowerBound + part * (range.upperBound - range.lowerBound)
                })
            }
            .frame(height: 44)
            // Drawn from left to right, then turned over as a whole, so that the finger and the knob always agree.
            .neverMirrored().flipsForRightToLeftLayoutDirection(true)
        }
        .foregroundStyle(.white)
        .accessibilityElement()
        .accessibilityLabel(Text(name))
        .accessibilityValue("\(Int(((value - range.lowerBound) / (range.upperBound - range.lowerBound) * 100).rounded())) percent")
        .accessibilityAdjustableAction { way in
            let step = (range.upperBound - range.lowerBound) / 10
            value = min(max(value + (way == .increment ? step : -step), range.lowerBound), range.upperBound)
        }
    }
}

/// The guide, in the chosen color when it is a stencil.
struct GuideView: View {
    let guide: Guide
    let color: Color
    var isFlipped = false

    var body: some View {
        Image(uiImage: guide.image).resizable().interpolation(.high).scaledToFit()
            .foregroundStyle(color)
            .scaleEffect(x: isFlipped ? -1 : 1)
    }
}

/// Lines on the left, the real picture on the right.
struct HalfAndHalf: View {
    let lines: Image
    let picture: Image
    let color: Color
    var cut = 0.5

    var body: some View {
        ZStack {
            lines.resizable().scaledToFit().foregroundStyle(color).mask(alignment: .leading) { part(from: 0, to: cut) }
            picture.resizable().scaledToFit().mask(alignment: .leading) { part(from: cut, to: 1) }
        }
    }

    private func part(from start: Double, to end: Double) -> some View {
        GeometryReader { space in Rectangle().frame(width: space.size.width * (end - start)).offset(x: space.size.width * start) }
    }
}

/// Fills the screen, and scrolls only when large text needs more room than there is.
/// A picture in it needs an `idealHeight`: without one it asks for its full size, and on a wide screen that pushes the buttons off the page.
struct FullPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { space in
            ScrollView { content.frame(maxWidth: .infinity, minHeight: space.size.height) }
                .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        }
    }
}

/// Dark green panel that holds the controls, with rounded top corners.
struct Panel<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 14) { content }
            .foregroundStyle(.white)
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background {
                // On the iPhone Duo the clock is at the side, and the color has to go on behind it.
                UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32).fill(Color.leaf).ignoresSafeArea(edges: .horizontal)
            }
            .background(alignment: .bottom) { Color.leaf.frame(height: 40).offset(y: 40).ignoresSafeArea() }
    }
}
