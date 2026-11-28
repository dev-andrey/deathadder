import DeathAdderKit
import SwiftUI

struct MenuView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("DeathAdder Elite").font(.headline)
                Spacer()
                Circle().fill(model.connected ? .green : .secondary).frame(width: 8)
                Text(model.connected ? "Connected" : "Not connected").foregroundStyle(.secondary)
            }

            GroupBox("Sensitivity") { dpi }
            GroupBox("Polling rate") {
                Picker("", selection: $model.profile.pollRate) {
                    ForEach(PollRate.allCases, id: \.self) { Text("\($0.rawValue) Hz") }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            GroupBox("Logo") { LedEditor(state: $model.profile.logo) }
            GroupBox("Scroll wheel") { LedEditor(state: $model.profile.scroll) }

            if let error = model.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            Divider()
            HStack {
                Toggle("Launch at login", isOn: $model.launchAtLogin)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding()
        .frame(width: 320)
    }

    private let minDPI = Double(Mouse.dpiRange.lowerBound), maxDPI = Double(Mouse.dpiRange.upperBound)

    private var dpi: some View {
        VStack(alignment: .leading) {
            HStack {
                // Logarithmic so everyday values (400–3200) get most of the track.
                Slider(
                    value: Binding(
                        get: { log(Double(model.profile.dpi) / minDPI) / log(maxDPI / minDPI) },
                        set: { model.profile.dpi = Int((minDPI * pow(maxDPI / minDPI, $0) / 100).rounded()) * 100 }
                    ),
                    in: 0...1
                )
                Text("\(model.profile.dpi)").monospacedDigit().frame(width: 48, alignment: .trailing)
            }
            HStack(spacing: 4) {
                ForEach(model.profile.presets, id: \.self) { preset in
                    Group {
                        if preset == model.profile.dpi {
                            Button("\(preset)") {}.buttonStyle(.borderedProminent)
                        } else {
                            Button("\(preset)") { model.profile.dpi = preset }.buttonStyle(.bordered)
                        }
                    }
                    .contextMenu {
                            Button("Remove") { model.profile.presets.removeAll { $0 == preset } }
                        }
                }
                Button { model.addPreset() } label: { Image(systemName: "plus") }
                    .help("Save current DPI as a preset (right-click a preset to remove it)")
            }
            .controlSize(.small)
        }
    }
}

private struct LedEditor: View {
    @Binding var state: LedState

    var body: some View {
        VStack(alignment: .leading) {
            Picker("Effect", selection: $state.kind) {
                ForEach(EffectKind.allCases) { Text($0.rawValue) }
            }
            if state.kind.colors > 0 {
                HStack {
                    ColorPicker("Color", selection: colorBinding(\.color), supportsOpacity: false)
                    if state.kind.colors > 1 {
                        ColorPicker("Second", selection: colorBinding(\.color2), supportsOpacity: false)
                    }
                }
            }
            if state.kind == .reactive {
                Picker("Duration", selection: $state.speed) {
                    ForEach(1...4, id: \.self) { Text("\($0)") }
                }
                .pickerStyle(.segmented)
            }
            HStack {
                Text("Brightness")
                Slider(
                    value: Binding(get: { Double(state.brightness) }, set: { state.brightness = Int($0) }),
                    in: 0...100, step: 5
                )
                Text("\(state.brightness)%").monospacedDigit().frame(width: 40, alignment: .trailing)
            }
        }
    }

    private func colorBinding(_ path: WritableKeyPath<LedState, RGB>) -> Binding<Color> {
        Binding(get: { state[keyPath: path].color }, set: { state[keyPath: path] = RGB($0) })
    }
}

extension RGB {
    var color: Color { Color(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255) }

    init(_ color: Color) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        func byte(_ v: CGFloat) -> UInt8 { UInt8((min(max(v, 0), 1) * 255).rounded()) }
        self.init(byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }
}
