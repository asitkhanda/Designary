import SwiftUI
import UIKit
import DesignaryCore

/// What a glyph needs to know to draw itself at rest on the button.
public struct MicGlyphContext: Sendable {
    /// True once the button starts to open into listening. A glyph can play its motion on this.
    public var isActive: Bool
    public var palette: GlowPalette
    /// Bar and icon colour that reads over the palette.
    public var ink: Color
}

/// The default glyph: an animated microphone from Kubai Icons (MIT), as a strip of 13 frames. The built-in presets use their
/// own coloured frames; any other palette uses the light or dark ink frames, chosen from the base colour's luminance.
///
/// Each icon has two poses, rest and active, and moves between them in 460 ms on the original easing curve. The view shows the
/// frame nearest to the current point of the motion, so a motion that is interrupted turns back from where it is.
public struct KubaiMicGlyph: View {
    private let context: MicGlyphContext
    private let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0
    @State private var motion: Task<Void, Never>?

    public init(_ context: MicGlyphContext, size: CGFloat = 44) {
        self.context = context
        self.size = size
    }

    private static let names = ["blue", "green", "yellow", "orange", "red", "berry"]

    static func assetName(for palette: GlowPalette) -> String {
        if let i = GlowPalette.presets.firstIndex(of: palette) { return "ki-mic-\(names[i])" }
        return palette.isLight ? "ki-mic-inkDark" : "ki-mic-inkLight"
    }

    public var body: some View {
        let frames = KubaiFrames.frames(named: Self.assetName(for: context.palette))
        Group {
            if frames.isEmpty {
                Color.clear
            } else {
                Image(uiImage: frames[min(frames.count - 1, max(0, Int((progress * Double(frames.count - 1)).rounded())))])
                    .resizable().interpolation(.high).scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { progress = context.isActive ? 1 : 0 }
        .onChange(of: context.isActive) { _, now in move(to: now ? 1 : 0) }
    }

    private func move(to target: Double) {
        motion?.cancel()
        if reduceMotion { progress = target; return }
        let from = progress, start = Date()
        motion = Task { @MainActor in
            while !Task.isCancelled {
                let k = min(1, Date().timeIntervalSince(start) / KubaiMotion.duration)
                progress = from + (target - from) * KubaiMotion.ease(k)
                if k >= 1 { break }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}

/// The frames of one icon, cut from its strip once and kept.
@MainActor
enum KubaiFrames {
    static let count = 13
    private static var cache: [String: [UIImage]] = [:]

    static func frames(named name: String) -> [UIImage] {
        if let hit = cache[name] { return hit }
        var out: [UIImage] = []
        if let strip = UIImage(named: name, in: .module, with: nil), let cg = strip.cgImage {
            let w = cg.width / count
            for i in 0..<count {
                if let cut = cg.cropping(to: CGRect(x: i * w, y: 0, width: w, height: cg.height)) {
                    out.append(UIImage(cgImage: cut, scale: strip.scale, orientation: .up))
                }
            }
        }
        cache[name] = out
        return out
    }
}

/// Kubai's motion: 460 ms on cubic-bezier(0.22, 1, 0.36, 1).
enum KubaiMotion {
    static let duration = 0.46

    /// The same cubic Bezier solve as the original, so the movement feels the same.
    static func ease(_ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        let (x1, y1, x2, y2) = (0.22, 1.0, 0.36, 1.0)
        let cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
        let cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
        var t = x
        for _ in 0..<8 {
            let e = ((ax * t + bx) * t + cx) * t - x
            if abs(e) < 1e-5 { break }
            let d = (3 * ax * t + 2 * bx) * t + cx
            if abs(d) < 1e-6 { break }
            t -= e / d
        }
        return ((ay * t + by) * t + cy) * t
    }
}
