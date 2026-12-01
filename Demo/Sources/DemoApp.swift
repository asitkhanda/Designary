import DesignaryGlow
import DesignaryMicButton
import SwiftUI

@main struct DemoApp: App {
    var body: some Scene {
        WindowGroup {
            if UserDefaults.standard.string(forKey: "p") != nil { SnapshotScene() } else { PlaygroundScene() }
        }
    }
}

private let presetNames = ["Blue", "Green", "Yellow", "Orange", "Red", "Berry"]

/// The interactive demo: pick a palette, switch light and dark, flip to a side panel, and tap the button.
struct PlaygroundScene: View {
    @State private var index = 0
    @State private var listening = false
    @State private var vertical = false
    @State private var dark = true
    @State private var trace = VoiceTrace()
    @State private var custom = false
    @State private var base = Color(red: 0.02, green: 0.32, blue: 0.87)
    @State private var a1 = Color(red: 0.12, green: 0.22, blue: 0.60)
    @State private var a2 = Color(red: 0.22, green: 0.40, blue: 0.84)
    @State private var a3 = Color(red: 0.22, green: 0.26, blue: 0.98)
    @State private var a4 = Color(red: 0.65, green: 0.37, blue: 0.92)

    private var palette: GlowPalette {
        custom ? GlowPalette(base: base, accents: (a1, a2, a3, a4)) : GlowPalette.presets[index]
    }

    var body: some View {
        GeometryReader { geo in
            let H = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let inset = geo.safeAreaInsets.bottom
            // The side panel is for wide layouts (an iPad held sideways); phones only get the bottom strip.
            let wide = geo.size.width >= 700 && geo.size.width > geo.size.height
            let vertical = self.vertical && wide
            ZStack(alignment: vertical ? .bottomTrailing : .bottom) {
                Color(.systemBackground).ignoresSafeArea()
                VStack(spacing: 12) {
                    Picker("Palette", selection: $index) { ForEach(0..<6, id: \.self) { Text(presetNames[$0]).tag($0) } }
                        .pickerStyle(.segmented).disabled(custom)
                    Toggle("Custom palette", isOn: $custom)
                    if custom {
                        HStack { ColorPicker("", selection: $base); ColorPicker("", selection: $a1); ColorPicker("", selection: $a2)
                            ColorPicker("", selection: $a3); ColorPicker("", selection: $a4) }
                    }
                    Toggle("Dark", isOn: $dark)
                    if wide { Toggle("Side panel", isOn: $vertical) }
                }
                .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                if vertical {
                    let pad = inset + 28
                    GlowBackdrop(palette: palette, trace: trace, isListening: listening, height: H,
                                 anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true, simulate: listening)
                        .frame(width: 220).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea()
                    MicButton(palette: palette, level: 0, isListening: listening, simulate: true) { listening.toggle() }
                        .padding(.bottom, pad).padding(.trailing, 52)
                } else {
                    let glowH = max(200, H * 0.3), pad = inset + 20
                    GlowBackdrop(palette: palette, trace: trace, isListening: listening, height: glowH,
                                 anchor: GlowAnchor(centerFromBottom: pad + 42), simulate: listening)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).ignoresSafeArea(edges: .bottom)
                    MicButton(palette: palette, level: 0, isListening: listening, simulate: true) { listening.toggle() }
                        .padding(.bottom, pad)
                }
            }
        }
        .preferredColorScheme(dark ? .dark : .light)
    }
}

/// A frozen frame for comparing screenshots: `-p 0.5 -theme blue -mode phone -clock 7.3`.
struct SnapshotScene: View {
    let d = UserDefaults.standard
    let trace = VoiceTrace()

    private func fill(at T: Double) {
        trace.reset()
        for i in 0..<100 {
            let age = Double(99 - i) * 0.04
            let phrase = max(0, sin(age * 1.3 + 0.5))
            let s = sin(age * 7)
            let level = min(1, 0.1 + 0.8 * phrase * (0.4 + 0.6 * s * s))
            let st = 3.0 * sin(age * 2.3)
            trace.push(level: level, hz: level > 0.2 ? 130 * pow(2, st / 12) : nil, at: T - age)
        }
    }

    var body: some View {
        let names = ["blue", "green", "yellow", "orange", "red", "berry"]
        let palette = GlowPalette.presets[names.firstIndex(of: d.string(forKey: "theme") ?? "blue") ?? 0]
        let p = d.string(forKey: "p") == nil ? 1 : d.double(forKey: "p")
        let panel = d.string(forKey: "mode") == "panel"
        let T = d.double(forKey: "clock")
        let _ = fill(at: T)
        GeometryReader { geo in
            let H = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let inset = geo.safeAreaInsets.bottom
            ZStack(alignment: panel ? .bottomTrailing : .bottom) {
                Color(.systemBackground).ignoresSafeArea()
                if panel {
                    let pad = inset + 28
                    ZStack(alignment: .bottom) {
                        GlowBackdrop(palette: palette, trace: trace, progress: p, height: H, anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true)
                            .frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea()
                        MicButton(palette: palette, level: 0, progress: p, action: {}).padding(.bottom, pad)
                    }
                    .frame(width: 220).ignoresSafeArea()
                } else {
                    let glowH = max(200, H * 0.3), pad = inset + 20
                    GlowBackdrop(palette: palette, trace: trace, progress: p, height: glowH, anchor: GlowAnchor(centerFromBottom: pad + 42))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).ignoresSafeArea(edges: .bottom)
                    MicButton(palette: palette, level: 0, progress: p, action: {}).padding(.bottom, pad)
                }
            }
            .ignoresSafeArea()
        }
        .effectClock(T)
    }
}
