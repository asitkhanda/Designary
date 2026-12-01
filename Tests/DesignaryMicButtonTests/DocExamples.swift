// The examples in README.md and skills/designary/ are copied from this file. They are compiled and rendered by
// DocExamplesTests, so the documentation cannot drift from the library.
import AVFoundation
import SwiftUI
import Testing
import UIKit
import DesignaryGlow
import DesignaryMicButton

// EXAMPLE: glow-only
struct GlowOnlyScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: .blue, trace: trace, isListening: isListening, height: 280, simulate: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            Button(isListening ? "Stop" : "Listen") { isListening.toggle() }
                .buttonStyle(.borderedProminent)
                .padding(.bottom, 40)
        }
    }
}
// END EXAMPLE

// EXAMPLE: glow-and-button
struct VoiceScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false
    private let palette = GlowPalette.green

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            // The default anchor puts the glow's core 96 pt above the bottom edge, behind a button with 20 pt of padding on a phone.
            GlowBackdrop(palette: palette, trace: trace, isListening: isListening, height: 280, simulate: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: palette, level: 0, isListening: isListening, simulate: true) {
                isListening.toggle()
            }
            .padding(.bottom, 20)
        }
    }
}
// END EXAMPLE

// EXAMPLE: real-microphone
@MainActor @Observable
final class VoiceInput {
    let trace = VoiceTrace()
    private(set) var level = 0.0
    private let engine = AVAudioEngine()

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        let detector = PitchDetector(sampleRate: format.sampleRate)
        let trace = trace
        // A buffer must hold at least `detector.window` samples (48 ms) for a pitch to be found; 4096 is comfortably more.
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            let rms = (samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count))).squareRoot()
            let level = min(1, Double(rms) * 8)
            trace.push(level: level, hz: detector.hz(samples), at: CACurrentMediaTime())
            Task { @MainActor in self?.level = level }
        }
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        trace.reset()
        level = 0
    }
}

struct MicrophoneScreen: View {
    @State private var input = VoiceInput()
    @State private var isListening = false
    private let palette = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: palette, trace: input.trace, isListening: isListening, height: 280)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: palette, level: input.level, isListening: isListening) {
                isListening.toggle()
                if isListening { try? input.start() } else { input.stop() }
            }
            .padding(.bottom, 20)
        }
    }
}
// END EXAMPLE

// EXAMPLE: side-panel
/// For a wide layout such as an iPad held sideways. Not for phones.
struct SidePanelScreen: View {
    @State private var trace = VoiceTrace()
    @State private var isListening = false
    private let palette = GlowPalette.berry

    var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 700 && geo.size.width > geo.size.height
            let pad = geo.safeAreaInsets.bottom + 28
            ZStack(alignment: .bottomTrailing) {
                Color(.systemBackground).ignoresSafeArea()
                if isWide {
                    GlowBackdrop(palette: palette, trace: trace, isListening: isListening,
                                 height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom,
                                 anchor: GlowAnchor(centerFromBottom: pad + 42), vertical: true, simulate: true)
                        .frame(width: 220)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea()
                    MicButton(palette: palette, level: 0, isListening: isListening, simulate: true) {
                        isListening.toggle()
                    }
                    .padding(.bottom, pad)
                    .padding(.trailing, 52)
                }
            }
        }
    }
}
// END EXAMPLE

// EXAMPLE: custom-progress-and-glyph
struct ManualProgressScreen: View {
    @State private var trace = VoiceTrace()
    @State private var progress = 0.0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: .orange, trace: trace, progress: progress, height: 280, simulate: progress > 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            MicButton(palette: .orange, level: 0, progress: progress, simulate: true, action: {
                withAnimation(.linear(duration: 1.3)) { progress = progress < 0.5 ? 1 : 0 }
            }, glyph: { context in
                Image(systemName: "mic.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(context.ink)
            })
            .padding(.bottom, 20)
        }
    }
}
// END EXAMPLE

@MainActor
@Suite struct DocExamplesTests {
    private func renders<V: View>(_ view: V) -> Bool {
        let r = ImageRenderer(content: view.frame(width: 390, height: 800).effectClock(3))
        return r.uiImage != nil
    }

    @Test func everyDocumentedExampleRenders() {
        #expect(renders(GlowOnlyScreen()))
        #expect(renders(VoiceScreen()))
        #expect(renders(MicrophoneScreen()))
        #expect(renders(SidePanelScreen()))
        #expect(renders(ManualProgressScreen()))
    }

    @Test func publicAPIsUsedInTheDocsExist() {
        let d = PitchDetector(sampleRate: 48000)
        #expect(d.window >= Int(48000 * 0.048))
        #expect(GlowAnchor.default.centerFromBottom == 96)
        #expect(GlowAnchor.default.horizontal == 0.5)
        #expect(GlowPalette.presets.count == 6)
    }
}
