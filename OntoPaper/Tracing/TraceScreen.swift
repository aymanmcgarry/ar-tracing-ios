import SwiftUI

/// The camera with the guide on top. Place it, lock it, draw.
struct TraceScreen: View {
    @Environment(Desk.self) private var desk
    @State private var isPeeking = false
    @State private var showsLock = false
    @State private var before: Placement?
    @State private var asksHand = false

    private var isHidden: Bool { isPeeking || desk.isLooking }
    private var isPlacing: Bool { desk.tracing == .placing }

    var body: some View {
        ZStack {
            GeometryReader { space in
                ZStack {
                    Color.black
                    PaperView(camera: desk.camera)
                    if let work = desk.work, let guide = work.guide { picture(work, guide, in: space.size) }
                }
                // The black fills the screen, so it takes every finger. A contentShape here would make VoiceOver outline the whole screen instead of the picture.
                .gesture(moves(in: space.size), including: isPlacing ? .all : .subviews)
                .onAppear { desk.onScreen(space.size) }
                .onChange(of: space.size) { _, size in desk.onScreen(size) }
            }
            .neverMirrored()
            .ignoresSafeArea()
            clockShade
            if showsLock {
                Image(systemName: "lock.fill").font(.system(size: 42)).foregroundStyle(Color.leaf).frame(width: 102, height: 102)
                    .background(.white, in: .circle).shadow(color: .black.opacity(0.25), radius: 15, y: 10)
                    .transition(.scale(scale: 0.6).combined(with: .opacity)).accessibilityHidden(true)
            }
            VStack(spacing: 0) {
                topRow.padding(.horizontal, 20).padding(.top, 6)
                if desk.isRecording { filming.padding(.top, 10).transition(.opacity) }
                Spacer()
                if isPlacing, desk.camera.seesWider, desk.camera.status == .live {
                    Button { withAnimation { desk.camera.switchView() } } label: { Text(verbatim: "\((desk.camera.isWide ? 0.5 : 1).formatted(.number.locale(Facts.locale)))×") }
                        .font(.bold(16)).foregroundStyle(.white).frame(width: 52, height: 44).background(Color(hex: 0x0A2F22).opacity(0.8), in: .capsule)
                        .buttonStyle(.plain).padding(.bottom, 12)
                        .accessibilityLabel(desk.camera.isWide ? Text("Closer view") : Text("Wider view, shows more paper"))
                }
                if desk.tracing == .locked, desk.work?.guide != nil { helpers.padding(.horizontal, 20).padding(.bottom, 12) }
                bottom
            }
            if case .broken(let reason) = desk.camera.status { failed(reason) }
        }
        .statusBarHidden(false)
        // The controls must never cover the paper.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onChange(of: desk.tracing) { old, new in
            guard new == .locked, old == .placing else { return }
            withAnimation(.bouncy) { showsLock = true }
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.easeOut) { showsLock = false }
            }
        }
    }

    /// The iPhone Duo shows a white clock at the side, right over the white paper. Other iPhones have no room at the side, so nothing shows there.
    private var clockShade: some View {
        GeometryReader { space in
            let sides = space.safeAreaInsets
            HStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .leading, endPoint: .trailing).frame(width: sides.leading * 1.3)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .leading, endPoint: .trailing).frame(width: sides.trailing * 1.3)
            }
            .frame(width: space.size.width + sides.leading + sides.trailing)
            .offset(x: -sides.leading)
        }
        .ignoresSafeArea(edges: .vertical)
        .neverMirrored().allowsHitTesting(false).accessibilityHidden(true)
    }

    // MARK: The picture

    private func picture(_ work: Work, _ guide: Guide, in screen: CGSize) -> some View {
        let size = work.placement.size(of: guide.size, in: screen)
        // The other parts stay faintly visible, so it is clear where the lines go on.
        return GuideView(guide: guide, color: desk.choices.guideColor.color, isFlipped: work.look.isFlipped)
            .opacity(isHidden ? 0 : work.strength * (desk.parts == nil ? 1 : 0.18))
            .animation(.easeOut(duration: 0.12), value: isPeeking)
            .animation(.easeInOut(duration: 0.35), value: desk.isLooking)
            .overlay { if isPlacing { handles(work, in: screen) } }
            .frame(width: size.width, height: size.height)
            // Before it gets its place, or VoiceOver would outline the whole screen instead of the picture.
            .contentShape(.accessibility, .rect)
            .accessibilityElement()
            .accessibilityLabel("Guide picture, \(work.title)")
            .accessibilityHint(isPlacing ? Text("Swipe up or down to resize") : Text(verbatim: ""))
            .accessibilityAdjustableAction { way in
                if isPlacing { resize(work, to: work.placement.scale * (way == .increment ? 1.1 : 1 / 1.1)) }
            }
            .rotationEffect(.radians(work.placement.angle))
            .position(work.placement.center(in: screen))
            .overlay { if let parts = desk.parts, !isHidden { onePart(parts, work, guide, in: screen) } }
    }

    private func onePart(_ parts: Parts, _ work: Work, _ guide: Guide, in screen: CGSize) -> some View {
        let size = work.placement.size(of: guide.size, in: screen), window = parts.frame(for: work.placement, picture: guide.size, in: screen)
        return GuideView(guide: guide, color: desk.choices.guideColor.color, isFlipped: work.look.isFlipped)
            .frame(width: size.width, height: size.height)
            .rotationEffect(.radians(work.placement.angle))
            .position(work.placement.center(in: screen))
            .mask { Rectangle().frame(width: window.width + 12, height: window.height + 12).blur(radius: 5).position(x: window.midX, y: window.midY) }
            .opacity(work.strength)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func handles(_ work: Work, in screen: CGSize) -> some View {
        ZStack {
            Rectangle().strokeBorder(.white, style: StrokeStyle(lineWidth: 2, dash: [7, 6])).shadow(color: .black.opacity(0.35), radius: 1)
            GeometryReader { space in
                ForEach(0..<4, id: \.self) { corner in
                    Circle().fill(.white).frame(width: 18, height: 18).shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                        .frame(width: 44, height: 44).contentShape(.circle)
                        .position(x: corner % 2 == 0 ? 0 : space.size.width, y: corner < 2 ? 0 : space.size.height)
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { drag in
                            let start = before ?? work.placement
                            before = start
                            let middle = start.center(in: screen)
                            let from = CGVector(dx: drag.startLocation.x - middle.x, dy: drag.startLocation.y - middle.y)
                            let to = CGVector(dx: drag.location.x - middle.x, dy: drag.location.y - middle.y)
                            resize(work, to: start.scale * hypot(to.dx, to.dy) / max(hypot(from.dx, from.dy), 1))
                            work.placement.angle = start.angle + atan2(to.dy, to.dx) - atan2(from.dy, from.dx)
                        }.onEnded { _ in before = nil })
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func resize(_ work: Work, to scale: Double) {
        work.placement.scale = min(max(scale, Placement.scales.lowerBound), Placement.scales.upperBound)
    }

    private func moves(in screen: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2).onChanged { drag in
            change { work, start in
                work.placement.x = min(max(start.x + drag.translation.width / screen.width, 0), 1)
                work.placement.y = min(max(start.y + drag.translation.height / screen.height, 0), 1)
            }
        }.onEnded { _ in before = nil }
        .simultaneously(with: MagnifyGesture().onChanged { pinch in
            change { work, start in resize(work, to: start.scale * pinch.magnification) }
        }.onEnded { _ in before = nil })
        .simultaneously(with: RotateGesture().onChanged { twist in
            change { work, start in work.placement.angle = start.angle + twist.rotation.radians }
        }.onEnded { _ in before = nil })
    }

    private func change(_ edit: (Work, Placement) -> Void) {
        guard isPlacing, let work = desk.work else { return }
        let start = before ?? work.placement
        before = start
        edit(work, start)
    }

    // MARK: Controls

    private var topRow: some View {
        HStack {
            RoundButton("chevron.backward", "Back", fill: Color(hex: 0x0A2F22).opacity(0.8), tint: .white, action: desk.leaveTrace)
            Spacer()
            status
            Spacer()
            if desk.camera.hasLamp {
                RoundButton(desk.camera.isLampOn ? "flashlight.on.fill" : "flashlight.off.fill", desk.camera.isLampOn ? "Turn the light off" : "Turn the light on",
                            fill: desk.camera.isLampOn ? Color(hex: 0xFFD23F) : Color(hex: 0x0A2F22).opacity(0.8), tint: desk.camera.isLampOn ? .ink : .white) { desk.camera.switchLamp() }
            } else { Color.clear.frame(width: 44, height: 44) }
        }
    }

    private var filming: some View {
        HStack(spacing: 7) {
            Circle().fill(Color.hot).frame(width: 9, height: 9)
            Text("Filming time-lapse").font(.bold(14))
        }
        .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 32).background(Color(hex: 0x0A2F22).opacity(0.8), in: .capsule)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var status: some View {
        switch desk.tracing {
        case .placing:
            Button { withAnimation(.snappy) { desk.work?.placement = Placement() } } label: { pill("arrow.counterclockwise", "Reset") }.buttonStyle(.plain)
        case .locked:
            if isHidden { pill("eye", "Guide hidden") }
            else if desk.camera.isDim, !desk.camera.isLampOn { pill("flashlight.on.fill", "Dark? Use the light") }
            else { Button(action: desk.liftLock) { pill("lock", "Locked in place") }.buttonStyle(.plain).accessibilityHint("Unlocks the picture") }
        case .moved, .liningUp: pill("arrow.triangle.2.circlepath", "Phone moved")
        }
    }

    private func pill(_ icon: String, _ text: Words) -> some View {
        Label { Text(text) } icon: { Image(systemName: icon) }.font(.bold(16)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.leading, 14).padding(.trailing, 18).frame(minHeight: 44).background(.white, in: .capsule)
    }

    @ViewBuilder private var bottom: some View {
        switch desk.tracing {
        case .placing:
            Panel {
                Text("Move it where you want the drawing").font(.strong(16))
                Button(action: desk.lock) { Label("Lock it here", systemImage: "lock") }.buttonStyle(.pill)
                    .disabled(desk.camera.status != .live || desk.work?.guide == nil)
            }
        case .locked: tracingPanel
        case .moved, .liningUp:
            Panel {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your phone moved a little").font(.title(27)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("The guide and your drawing may no longer match.").font(.plain()).foregroundStyle(Color.pale).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 10) {
                    Button { Task { await desk.lineUp() } } label: { if desk.tracing == .liningUp { ProgressView().tint(.white) } else { Text("Line up") } }.buttonStyle(.pill)
                    Button("I’ll drag it") { desk.dragInstead() }.buttonStyle(.pill(.white.opacity(0.12), .white))
                }
                .disabled(desk.tracing == .liningUp)
            }
        }
    }

    private var tracingPanel: some View {
        Panel {
            if let work = desk.work {
                @Bindable var work = work
                Slide(name: "Fade", value: $work.strength, range: 0.05...1).opacity(isPeeking ? 0.5 : 1)
            }
            HStack(spacing: 10) {
                Label("Hold to hide", systemImage: "eye").font(.bold(16)).foregroundStyle(isPeeking ? Color.ink : .white)
                    .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 54).background(isPeeking ? .white : .white.opacity(0.12), in: .capsule)
                    .contentShape(.capsule)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in isPeeking = true }.onEnded { _ in isPeeking = false })
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton).accessibilityLabel(isPeeking ? Text("Show the guide") : Text("Hide the guide"))
                    .accessibilityAction { isPeeking.toggle() }
                    .accessibilityIdentifier("peek")
                Button { Task { await desk.finish() } } label: { if desk.isFinishing { ProgressView().tint(Color.ink) } else { Text("Finish") } }
                    .buttonStyle(.pill(.white, .ink, height: 54)).frame(width: 118).disabled(desk.isFinishing)
            }
        }
    }

    @ViewBuilder private var helpers: some View {
        if desk.parts == nil {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { partByPart; liftToLook(isShort: false) }
                HStack(spacing: 10) { partByPart; liftToLook(isShort: true) }
            }
        } else { partByPart }
    }

    /// White while it is on.
    private func liftToLook(isShort: Bool) -> some View {
        let isOn = desk.choices.liftsToLook
        return Button { withAnimation(.snappy) { desk.switchLiftToLook(!isOn) } } label: {
            HStack(spacing: 8) {
                Image(systemName: isOn ? "hand.raised.fill" : "hand.raised.slash")
                if !isShort { Text("Lift to look").fixedSize() }
            }
            .font(.bold(16)).foregroundStyle(isOn ? Color.ink : .white)
            .padding(.horizontal, isShort ? 0 : 16).frame(minWidth: 52, minHeight: 44).background(isOn ? .white : Color(hex: 0x0A2F22).opacity(0.8), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Lift to look"))
        .accessibilityHint(Text("Hides the guide for a moment when your hand leaves the paper"))
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
    }

    /// Draws one part at a time, in an order that keeps the hand off finished pencil lines.
    @ViewBuilder private var partByPart: some View {
        if let parts = desk.parts {
            HStack(spacing: 2) {
                step("chevron.backward", "Previous part") { desk.parts?.back() }.disabled(parts.isFirst).opacity(parts.isFirst ? 0.4 : 1)
                Text("Part \(parts.number) of \(parts.count)").font(.bold(16)).monospacedDigit().fixedSize().contentTransition(.numericText())
                step("chevron.forward", "Next part") { desk.parts?.next() }.disabled(parts.isLast).opacity(parts.isLast ? 0.4 : 1)
                step("xmark", "Whole picture") { desk.parts = nil }
            }
            .foregroundStyle(.white).background(Color(hex: 0x0A2F22).opacity(0.8), in: .capsule)
        } else {
            Button { asksHand = true } label: {
                Label("Part by part", systemImage: "square.grid.2x2").fixedSize().font(.bold(16)).foregroundStyle(.white)
                    .padding(.horizontal, 18).frame(minHeight: 44).background(Color(hex: 0x0A2F22).opacity(0.8), in: .capsule)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $asksHand) { whichHand }
        }
    }

    /// On solid white, because Apple's own question is see-through and its small text was hard to read over the camera.
    private var whichHand: some View {
        VStack(spacing: 12) {
            Text("Which hand do you draw with?").font(.bold(18)).accessibilityAddTraits(.isHeader)
            Text("The parts come in an order that keeps your hand off finished lines.").font(.plain(16))
            HStack(spacing: 10) {
                Button("Left hand") { start(with: .left) }
                Button("Right hand") { start(with: .right) }
            }
            .buttonStyle(.pill(.leaf, .white, height: 50)).padding(.top, 4)
        }
        .multilineTextAlignment(.center).foregroundStyle(Color.ink)
        .fixedSize(horizontal: false, vertical: true)
        .padding(20).frame(width: 320)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .presentationBackground(.white)
        .presentationCompactAdaptation(.popover)
    }

    private func start(with hand: Parts.Hand) {
        asksHand = false
        desk.drawInParts(with: hand)
    }

    private func step(_ icon: String, _ name: Words, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.25), action) } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).frame(width: 48, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(name))
    }

    private func failed(_ reason: String) -> some View {
        VStack(spacing: 16) {
            Text(reason).font(.strong()).multilineTextAlignment(.center)
            Button("Try again", action: desk.openCamera).buttonStyle(.pill)
        }
        .foregroundStyle(Color.ink).padding(24).background(.white, in: .rect(cornerRadius: 28)).padding(36)
    }
}
