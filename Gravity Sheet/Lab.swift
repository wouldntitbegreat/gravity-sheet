// Copyright © 2026 Wouldn’t It Be Great

import SwiftUI
import CoreMotion

@main struct GravitySheetApp: App {
    var body: some Scene { WindowGroup { Lab() } }
}

// Each view occupies one physical half. Core Motion expresses gravity in that view’s frame.
private final class GravityView: UIView {
    let manager = CMMotionManager()
    var sample: (Double?) -> Void = { _ in }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        manager.stopDeviceMotionUpdates()
        manager.deviceMotionBody = nil
        guard window != nil, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionBody = self
        manager.deviceMotionUpdateInterval = 0.2
        manager.startDeviceMotionUpdates(to: .main) { [weak self] reading, _ in
            self?.sample(reading.map { abs($0.gravity.z) })
        }
    }
}

private struct GravityProbe: UIViewRepresentable {
    let sample: (Double?) -> Void
    func makeUIView(context: Context) -> GravityView {
        let view = GravityView()
        view.sample = sample
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: GravityView, context: Context) { view.sample = sample }
    static func dismantleUIView(_ view: GravityView, coordinator: ()) {
        view.manager.stopDeviceMotionUpdates()
        view.manager.deviceMotionBody = nil
    }
}

struct Trial: Codable, Identifiable {
    var id = UUID()
    let expected: Side?
    let baseline: Side?
    var actual: Side?
    let origin: Origin, follow: Bool, tilt: Bool, input: String, level: Side?
    var gripChanged: Bool?
}

struct Lab: View {
    @State private var leftGravity: Double?
    @State private var rightGravity: Double?
    @State private var hinge: DeviceHinge?
    @State private var systemTrial = false
    @State private var nativeSheet = false
    @State private var placedSheet: Side?
    @State private var gridApplied = false
    @State private var observed: Side?
    private enum Screen: String { case paper = "Paper", settings = "Settings", testing = "Testing" }
    @State private var screen: Screen = .paper
    @State private var noteHasGrid = false
    @State private var ready = false
    @State private var follow = false
    @State private var tilt = false
    @State private var active: Trial?
    @AppStorage("placement-trials-v1") private var saved = Data()
    var trials: [Trial] { (try? JSONDecoder().decode([Trial].self, from: saved)) ?? [] }
    var level: Side? {
        guard hinge?.status == .partiallyOpen, let leftGravity, let rightGravity,
              abs(leftGravity - rightGravity) > 0.08 else { return nil }
        return leftGravity > rightGravity ? .left : .right
    }
    var sensorStatus: String {
        guard let hinge else { return "Waiting for the inside display’s hinge reading" }
        let angle = Int(hinge.angle.degrees.rounded())
        guard hinge.status == .partiallyOpen else { return "Fold \(angle)° · Open partway for a tilt trial" }
        guard leftGravity != nil, rightGravity != nil else { return "Fold \(angle)° · Waiting for gravity" }
        return "Fold \(angle)° · " + (level.map { "\($0.rawValue) half is flatter" } ?? "Neither half is clearly flatter")
    }
    func openSheet(_ origin: Origin, trialLabel: String = "") {
        guard active == nil, placedSheet == nil, !nativeSheet else { return }
        let target = placement(origin: origin, follow: follow, tilt: tilt, level: level, baseline: nil)
        gridApplied = false
        observed = nil
        systemTrial = target == nil
        if screen == .testing {
            active = Trial(expected: nil, baseline: nil, actual: target,
                           origin: origin, follow: follow, tilt: tilt,
                           input: trialLabel + (systemTrial ? "System sheet · " : "") + sensorStatus, level: level)
        }
        if let target { withAnimation { placedSheet = target } }
        else { nativeSheet = true }
    }
    private var gridControls: some View {
        VStack(alignment: .leading) {
            Toggle(isOn: Binding(
                get: { screen == .testing ? gridApplied : noteHasGrid },
                set: { enabled in
                    if screen == .testing {
                        gridApplied = enabled
                    } else {
                        noteHasGrid = enabled
                    }
                }
            )) {
                Label("Show Grid", systemImage: "square.grid.3x3")
            }
            .padding()
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }
    private func dismissGridControls() {
        closeSheet()
        if !gridApplied { active = nil }
    }
    private var sideTray: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: dismissGridControls) {
                    Image(systemName: "xmark")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Close Paper")
                Text("Paper")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity)
                Color.clear.frame(width: 44, height: 1)
                    .accessibilityHidden(true)
            }
            .padding([.horizontal, .top], 16)
            gridControls
        }
    }
    private var choices: some View {
        NavigationStack {
            gridControls
                .navigationTitle("Paper")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel, action: dismissGridControls) {
                            Image(systemName: "xmark")
                        }
                        .accessibilityLabel("Close Paper")
                    }
                }
        }
    }
    func closeSheet() {
        // Remove the modal hit surface as soon as its close control is pressed.
        var dismissal = Transaction()
        dismissal.disablesAnimations = true
        withTransaction(dismissal) {
            nativeSheet = false
            placedSheet = nil
        }
    }
    func finish(_ changed: Bool) {
        guard var trial = active else { return }
        if systemTrial { guard let observed else { return }; trial.actual = observed }; trial.gripChanged = changed
        if let data = try? JSONEncoder().encode([trial] + trials) { saved = data }
        active = nil
    }
    private func sheetWidth(on side: Side, in geometry: GeometryProxy) -> CGFloat {
        let width = geometry.size.width
        let fold = geometry.reservedRegions(kind: .division, layoutDirectionBehavior: .fixed)
            .map(\.frame)
            .filter { $0.height > $0.width && $0.minX > 0 && $0.maxX < width }
            .min { abs($0.midX - width / 2) < abs($1.midX - width / 2) }
        guard let fold else { return width / 2 }
        return side == .left ? fold.minX : width - fold.maxX
    }
    private var placementRules: some View {
        Section("Placement rules") {
            Toggle("Same side as button", isOn: $follow)
            Toggle(isOn: $tilt) {
                Text("Which way is down?")
                Text("Use gravity to choose the half that’s closer to lying flat.")
            }
        }
        .disabled(active != nil)
    }
    private var centerButtonWidth: CGFloat {
        hinge?.status == .partiallyOpen ? 290 : 180
    }
    private var sampleNote: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("When you tap a button below, which side of the Duo should the sheet open on?")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
            Spacer()
            HStack(spacing: 16) {
                ForEach(Origin.allCases, id: \.self) { origin in
                    Button {
                        openSheet(origin)
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: "square.grid.3x3")
                            Text(origin == .hinge ? "Center" : origin.rawValue).font(.caption)
                        }
                        .frame(maxWidth: origin == .hinge ? centerButtonWidth : 96, minHeight: 54)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .frame(maxWidth: origin == .hinge ? centerButtonWidth + 32 : .infinity)
                    .accessibilityLabel("Open Paper, " + (origin == .hinge ? "Center" : origin.rawValue))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.vertical, 6)
            .padding(.horizontal)
        }
        .padding(.bottom)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            if noteHasGrid {
                Canvas { context, size in
                    var lines = Path()
                    for x in stride(from: CGFloat.zero, to: size.width, by: 24) {
                        lines.move(to: CGPoint(x: x, y: 0))
                        lines.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for y in stride(from: CGFloat.zero, to: size.height, by: 24) {
                        lines.move(to: CGPoint(x: 0, y: y))
                        lines.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(lines, with: .color(.secondary.opacity(0.25)))
                }.accessibilityHidden(true)
            }
        }
    }
    var body: some View {
        NavigationStack {
            Group {
                if screen == .testing {
                    Form {
                        placementRules
                        Section {
                            Text(sensorStatus).font(.subheadline.monospacedDigit())
                            Button("Reset note to plain paper") { noteHasGrid = false }.disabled(!noteHasGrid)
                        }
                        if !ready {
                            Section("Open your Duo partway") {
                                Text("Use the inside screen. Hold the phone like an open book, with the fold running up and down and both halves visible.")
                                Text("For the first trial, hold the right half a little flatter than the left. Keep a comfortable bend in the middle.")
                                Text("Open Paper to see where the sheet lands. Leave both switches off to try the system sheet.")
                                Button("I’m holding it this way · Start") { ready = true }
                            }
                        } else {
                            Section("Open Paper") {
                                if active == nil {
                                    HStack { ForEach(Origin.allCases, id: \.self) { origin in
                                        Button {
                                            openSheet(origin)
                                        } label: {
                                            Text(origin == .hinge ? "Center" : origin.rawValue)
                                                .frame(minWidth: 44, maxWidth: 96, minHeight: 44)
                                                .contentShape(Rectangle())
                                        }.buttonStyle(.glass).frame(maxWidth: .infinity)
                                    } }
                                } else if gridApplied {
                                    if systemTrial {
                                        Text("Which half held the system sheet?")
                                        HStack { ForEach(Side.allCases, id: \.self) { side in
                                            Button(side.rawValue) { observed = side }.buttonStyle(.bordered).tint(observed == side ? .indigo : .gray)
                                        } }
                                        Button("Spanned both halves · discard trial") { active = nil }
                                    }
                                    Text("Did you shift your grip to use the grid switch?")
                                    HStack { Button("No · save") { finish(false) }; Button("Yes · save") { finish(true) } }.buttonStyle(.bordered).disabled(systemTrial && observed == nil)
                                    Button("Discard trial") { active = nil }
                                }
                            }
                            bonusTrial
                            Section("Saved trials · \(trials.count)") {
                                ForEach(trials) { t in
                                    VStack(alignment: .leading) {
                                        if let expected = t.expected, let actual = t.actual {
                                            Text("Expected \(expected.rawValue) · Opened on \(actual.rawValue)").bold()
                                        } else if let actual = t.actual {
                                            Text("Opened on \(actual.rawValue)").bold()
                                        }
                                        Text("\(t.origin.rawValue) tap · Follow \(t.follow ? "on" : "off") · Tilt \(t.tilt ? "on" : "off") · Grip \(t.gripChanged == true ? "changed" : "steady")")
                                        Text("\(t.input) · Level \(t.level?.rawValue ?? "undetermined")").foregroundStyle(.secondary)
                                    }.font(.caption)
                                }
                            }
                        }
                    }
                } else if screen == .settings {
                    Form { placementRules }
                } else {
                    sampleNote
                }
            }
            .navigationTitle(screen.rawValue)
            .navigationBarTitleDisplayMode(screen == .paper ? .large : .inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if screen == .paper {
                        Button { screen = .settings } label: {
                            Image(systemName: "gearshape").foregroundStyle(.primary)
                        }
                        .accessibilityLabel("Settings")
                        .contextMenu {
                            Button("Testing", systemImage: "testtube.2") { screen = .testing }
                        }
                    } else {
                        Button { screen = .paper } label: {
                            Image(systemName: "xmark").foregroundStyle(.primary)
                        }
                        .accessibilityLabel(screen == .testing ? "Close testing" : "Close settings")
                        .disabled(active != nil)
                    }
                }
            }
        }
        .accessibilityHidden(placedSheet != nil)
        .sheet(isPresented: $nativeSheet, onDismiss: { if screen == .testing && !nativeSheet && placedSheet == nil && !gridApplied { active = nil } }) {
            choices.presentationDetents([.height(200), .medium]).presentationDragIndicator(.visible)
        }
        .overlay {
            if let placedSheet {
                GeometryReader { geo in
                    let sheetWidth = sheetWidth(on: placedSheet, in: geo)
                    ZStack(alignment: .bottom) {
                        Color.black.opacity(0.32).ignoresSafeArea()
                        sideTray.frame(width: sheetWidth, height: min(240, geo.size.height))
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
                            .offset(x: (placedSheet == .left ? -1 : 1) * (geo.size.width - sheetWidth) / 2)
                            .transition(.move(edge: .bottom))
                    }
                }
            }
        }
        .background {
            GeometryReader { geo in
                ZStack {
                    GravityProbe { leftGravity = $0 }.frame(width: 8, height: 8)
                        .position(x: geo.size.width * 0.25, y: geo.size.height / 2)
                    GravityProbe { rightGravity = $0 }.frame(width: 8, height: 8)
                        .position(x: geo.size.width * 0.75, y: geo.size.height / 2)
                }.accessibilityHidden(true).allowsHitTesting(false)
            }
        }
        .onHingeChange { _, context in hinge = context.hinge }
    }
    @State private var moveBonusButton = false
    @State private var settledSide: Side = .right

    private var bonusTrial: some View {
        Section("Bonus · button placement") {
            Toggle("Move button with tilt", isOn: $moveBonusButton)
            let side: Side = moveBonusButton ? settledSide : .right
            Button("Paper") {
                openSheet(side == .left ? .left : .right,
                          trialLabel: moveBonusButton ? "Movable button · " : "Fixed button · ")
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity, alignment: side == .left ? .leading : .trailing)
            .environment(\.layoutDirection, .leftToRight)
            .task(id: moveBonusButton ? level : nil) {
                guard moveBonusButton else { settledSide = .right; return }
                let candidate = level ?? .right
                do {
                    try await Task.sleep(for: .milliseconds(650))
                    try Task.checkCancellation()
                    settledSide = candidate
                } catch { return }
            }
        }
        .disabled(active != nil)
    }

}
