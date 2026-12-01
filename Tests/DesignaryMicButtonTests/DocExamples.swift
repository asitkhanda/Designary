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
/// Keeps the most recent samples, so a pitch can be found even when the system delivers small buffers.
final class SampleWindow: @unchecked Sendable {
    private var samples: [Float] = []
    private let capacity: Int
    private let lock = NSLock()

    init(capacity: Int) { self.capacity = capacity }

    func append(_ new: UnsafeBufferPointer<Float>) -> [Float] {
        lock.lock(); defer { lock.unlock() }
        samples.append(contentsOf: new)
        if samples.count > capacity { samples.removeFirst(samples.count - capacity) }
        return samples
    }
}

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
        // Always the real sample rate: the detector works at any rate, but not at the wrong one.
        let detector = PitchDetector(sampleRate: format.sampleRate)
        let recent = SampleWindow(capacity: detector.window)
        let trace = trace
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let fresh = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
            let rms = (fresh.reduce(0) { $0 + $1 * $1 } / Float(max(1, fresh.count))).squareRoot()
            let level = min(1, Double(rms) * 8)
            // `hz` returns nil until `recent` holds a full window (48 ms), then whenever the sound is not clearly voiced.
            trace.push(level: level, hz: detector.hz(recent.append(fresh)), at: CACurrentMediaTime())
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

// EXAMPLE: visualiser-microphone
struct VisualiserMicrophoneScreen: View {
    @State private var input = VoiceInput()
    @State private var isListening = false
    private let palette = GlowPalette(base: 0x7B2FF7, accents: (0x5B1FD1, 0xA66BFF, 0xE056FD, 0x4D7CFF))

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()
            GlowBackdrop(palette: palette, trace: input.trace, isListening: isListening, height: 280)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            Button(isListening ? "Stop" : "Listen") {
                isListening.toggle()
                if isListening { try? input.start() } else { input.stop() }
            }
            .buttonStyle(.borderedProminent)
            .padding(.bottom, 40)
        }
    }
}
// END EXAMPLE

// EXAMPLE: visualiser-side-panel
/// For a wide layout such as an iPad held sideways. Not for phones.
struct VisualiserSidePanelScreen: View {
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
                    Button(isListening ? "Stop" : "Listen") { isListening.toggle() }
                        .buttonStyle(.borderedProminent)
                        .padding(.bottom, pad)
                        .padding(.trailing, 72)
                }
            }
        }
    }
}
// END EXAMPLE

// EXAMPLE: mic-button-only
struct MicButtonOnlyScreen: View {
    @State private var isListening = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            MicButton(palette: .red, level: 0, isListening: isListening, simulate: true) {
                isListening.toggle()
            }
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
        #expect(renders(VisualiserMicrophoneScreen()))
        #expect(renders(VisualiserSidePanelScreen()))
        #expect(renders(MicButtonOnlyScreen()))
        #expect(renders(ManualProgressScreen()))
    }

    /// The documented recipe: small buffers fed through a rolling window still find the pitch.
    @Test func rollingWindowFindsPitchFromSmallBuffers() {
        for rate in [16000.0, 44100, 48000] {
            let detector = PitchDetector(sampleRate: rate)
            let recent = SampleWindow(capacity: detector.window)
            var found: Double?
            var phase = 0
            for _ in 0..<12 {
                let chunk = (0..<512).map { i in Float(0.4 * sin(2 * Double.pi * 130 * Double(phase + i) / rate)) }
                phase += 512
                let hz = chunk.withUnsafeBufferPointer { detector.hz(recent.append($0)) }
                if hz == nil { #expect(phase <= detector.window + 512, "no pitch should be reported before a full window") }
                found = hz ?? found
            }
            #expect(abs((found ?? 0) - 130) < 2, "rate \(rate): \(String(describing: found))")
        }
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func markdownFiles() -> [URL] {
        let fm = FileManager.default
        var out: [URL] = []
        for dir in ["", "docs", "site", "skills/designary", "skills/designary/references"] {
            let url = Self.root.appendingPathComponent(dir)
            for name in (try? fm.contentsOfDirectory(atPath: url.path)) ?? [] where name.hasSuffix(".md") {
                out.append(url.appendingPathComponent(name))
            }
        }
        return out
    }

    /// An empty doc file is a failed write, not a document.
    @Test func noDocFileIsEmpty() throws {
        let files = markdownFiles()
        #expect(files.count >= 12, "expected the README, docs, site notes and skill files, found \(files.count)")
        for f in files {
            let size = (try? FileManager.default.attributesOfItem(atPath: f.path)[.size] as? Int) ?? 0
            #expect((size ?? 0) > 100, "\(f.lastPathComponent) is empty or nearly empty (\(size ?? 0) bytes)")
        }
    }

    /// Every complete example in the docs must be exactly the code this file compiles.
    @Test func docExamplesAreTheCompiledCode() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath), encoding: .utf8)
        var checked = 0
        for f in markdownFiles() {
            let text = try String(contentsOf: f, encoding: .utf8)
            #expect(!text.contains("{{ex:"), "\(f.lastPathComponent) has an unfilled placeholder")
            for part in text.components(separatedBy: "```swift\n").dropFirst() {
                guard let block = part.components(separatedBy: "```").first else { continue }
                let lines = block.split(separator: "\n", omittingEmptySubsequences: false)
                let body = lines.filter { !$0.hasPrefix("import ") }.joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard body.contains("struct ") && body.contains(": View") || body.contains("final class VoiceInput") else { continue }
                // A block may hold several declarations separated by blank lines; API signature listings (no `var body`) are skipped.
                for chunk in body.components(separatedBy: "\n\n") where chunk.contains("var body") || chunk.hasPrefix("final class ") || chunk.hasPrefix("@MainActor") || chunk.hasPrefix("/// Keeps") {
                    #expect(source.contains(chunk), "\(f.lastPathComponent): a code block differs from DocExamples.swift: \(chunk.prefix(60))")
                    checked += 1
                }
            }
        }
        #expect(checked >= 20, "only \(checked) example chunks were checked")
    }

    @Test func publicAPIsUsedInTheDocsExist() {
        let d = PitchDetector(sampleRate: 48000)
        #expect(d.window >= Int(48000 * 0.048))
        #expect(GlowAnchor.default.centerFromBottom == 96)
        #expect(GlowAnchor.default.horizontal == 0.5)
        #expect(GlowPalette.presets.count == 6)
    }
}
