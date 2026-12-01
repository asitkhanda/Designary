@_exported import DesignaryCore
import SwiftUI

/// A glass microphone button that turns into a voice meter.
///
/// At rest it is an 84 pt glass orb over a soft liquid of the palette's colours, with a microphone glyph on it. As it starts
/// to listen the glass reshapes into a 116 x 56 pill, the microphone's capsule becomes the middle of five voice bars, the
/// other bars slide out of it, and the liquid hands its colour over to ``DesignaryGlow``'s backdrop. Reversed, it folds back.
///
///     MicButton(palette: .blue, level: level, isListening: isListening) { isListening.toggle() }
///
/// The liquid is drawn behind the glass as a sibling, because clear glass refracts whatever is behind it. Both products read
/// the same timeline, so give the glow and the button the same `isListening` (or the same `progress`) to keep them in step.
public struct MicButton<Glyph: View>: View {
    private let palette: GlowPalette
    private let level: Double
    private let progress: Double
    private let listening: Bool?
    private let timing: Animation?
    private let simulate: Bool
    private let size: CGFloat
    private let ink: Color
    private let action: () -> Void
    private let glyph: (MicGlyphContext) -> Glyph
    @State private var follower = LevelFollower()

    /// With the built-in timing and haptic: 1.3 s to open and 1.3 / 1.1 s to close, linearly.
    /// - Parameters:
    ///   - palette: The five colours. The base and accents colour the liquid; `palette.ink` colours the bars.
    ///   - level: The microphone level, 0 to 1. It is smoothed for you.
    ///   - isListening: Whether the button is open.
    ///   - simulate: Drive the bars with a made-up voice instead of `level`.
    ///   - size: Diameter of the resting orb in points; everything scales with it.
    ///   - ink: Bar colour; defaults to `palette.ink`.
    ///   - glyph: The resting icon, drawn over the glass and faded out as the bars grow in.
    public init(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84, ink: Color? = nil,
                action: @escaping () -> Void, @ViewBuilder glyph: @escaping (MicGlyphContext) -> Glyph) {
        self.palette = palette
        self.level = level
        self.progress = isListening ? 1 : 0
        self.listening = isListening
        self.timing = .linear(duration: isListening ? Motion.timeline : Motion.timeline / Motion.reverseSpeed)
        self.simulate = simulate
        self.size = size
        self.ink = ink ?? palette.ink
        self.action = action
        self.glyph = glyph
    }

    /// With raw progress, for custom control: 0 is the resting orb, 1 the open pill. Animate it yourself; no animation or
    /// haptic is added.
    public init(palette: GlowPalette, level: Double, progress: Double, simulate: Bool = false, size: CGFloat = 84, ink: Color? = nil,
                action: @escaping () -> Void, @ViewBuilder glyph: @escaping (MicGlyphContext) -> Glyph) {
        self.palette = palette
        self.level = level
        self.progress = progress
        self.listening = nil
        self.timing = nil
        self.simulate = simulate
        self.size = size
        self.ink = ink ?? palette.ink
        self.action = action
        self.glyph = glyph
    }

    public var body: some View {
        MicButtonLayer(p: progress, palette: palette, follower: follower, level: level, simulate: simulate, size: size, ink: ink,
                       action: action, glyph: glyph)
            .animation(timing, value: progress)
            .sensoryFeedback(.impact(weight: .light), trigger: listening ?? false)
            .accessibilityLabel(listening == true ? "Stop listening" : "Start listening")
    }
}

extension MicButton where Glyph == KubaiMicGlyph {
    /// With the default microphone glyph.
    public init(palette: GlowPalette, level: Double, isListening: Bool, simulate: Bool = false, size: CGFloat = 84, ink: Color? = nil,
                action: @escaping () -> Void) {
        self.init(palette: palette, level: level, isListening: isListening, simulate: simulate, size: size, ink: ink, action: action) {
            KubaiMicGlyph($0, size: 44 * size / 84)
        }
    }

    /// With raw progress and the default microphone glyph.
    public init(palette: GlowPalette, level: Double, progress: Double, simulate: Bool = false, size: CGFloat = 84, ink: Color? = nil,
                action: @escaping () -> Void) {
        self.init(palette: palette, level: level, progress: progress, simulate: simulate, size: size, ink: ink, action: action) {
            KubaiMicGlyph($0, size: 44 * size / 84)
        }
    }
}

struct MicButtonLayer<Glyph: View>: View, Animatable {
    var p: Double
    let palette: GlowPalette
    let follower: LevelFollower
    let level: Double
    let simulate: Bool
    let size: CGFloat
    let ink: Color
    let action: () -> Void
    let glyph: (MicGlyphContext) -> Glyph
    @Environment(\.effectClock) private var clock

    nonisolated var animatableData: Double {
        get { p }
        set { p = newValue }
    }

    private let barX: [Double] = [-20, -10, 0, 10, 20]
    private let barRest: [Double] = [14, 22, 30, 22, 14]

    var body: some View {
        let k = size / 84
        let q = Motion.inOut3(Motion.at(p, 0.05, 0.6))
        ZStack {
            LiquidOrb(p: p, palette: palette, k: k)
            Button(action: action) {
                // The content is part of the glass's own view, so it is drawn on top of the glass rather than under it.
                Color.clear
                    .frame(width: (84 + 32 * q) * k, height: (84 - 28 * q) * k)
                    .overlay { content(k: k) }
                    .glassEffect(.clear.interactive(), in: .rect(cornerRadius: (42 - 14 * q) * k))
                    .frame(width: 116 * k, height: 84 * k)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .frame(width: 116 * k, height: 84 * k)
    }

    private func content(k: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: p > 0.001 && p < 0.999 ? 1.0 / 60 : 1.0 / 30)) { ctx in
            let t = clock ?? ctx.date.timeIntervalSinceReferenceDate
            let lv = follower.step(target: simulate ? VoiceTrace.simulatedLevel(at: t) : level, now: t)
            Canvas { c, size in
                let m = Motion.inOut3(Motion.at(p, 0, 0.45))
                let live = Motion.out2(Motion.at(p, 0.35, 0.3))
                let cx = size.width / 2, cy = size.height / 2
                // The bars all grow out of nothing; the middle one grows out of the microphone's capsule.
                let lvl = max(0.1, lv)
                for i in 0..<5 {
                    let voice = 8 + lvl * 34 * (0.45 + 0.55 * abs(sin(t * 9 + Double(i) * 1.7)))
                    let end = barRest[i] + (voice - barRest[i]) * live
                    let middle = i == 2
                    let w = (middle ? 7.5 - 2.5 * m : 5) * k
                    let h = (middle ? 15 + (end - 15) * m : end * m) * k
                    if h < 0.5 { continue }
                    let x = cx + barX[i] * m * k - w / 2
                    let y = cy + (middle ? -3.75 * (1 - m) * k : 0) - h / 2
                    c.opacity = Motion.clamp01(m * 2.5)
                    c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: w / 2), with: .color(ink))
                }
            }
        }
        .frame(width: 116 * k, height: 84 * k)
        .overlay {
            // Rest: the glyph. Starting to listen plays its motion while it gives way to the voice bars.
            glyph(MicGlyphContext(isActive: p > 0.02, palette: palette, ink: ink))
                .opacity(1 - Motion.clamp01(Motion.at(p, 0, 0.3)))
                .scaleEffect(1 - 0.25 * Motion.at(p, 0, 0.3))
        }
        .allowsHitTesting(false)
    }
}

/// The button's liquid body at rest: soft colours that drift around the orb's middle at different speeds, so it never looks
/// still. It lives inside the glass's footprint and takes its shape as the orb turns into the pill, then fades as the
/// palette's colour pours out into the glow.
struct LiquidOrb: View {
    let p: Double
    let palette: GlowPalette
    let k: CGFloat
    @Environment(\.effectClock) private var clock

    private typealias Blob = (rx: Double, ry: Double, speed: Double, phase: Double, size: Double, color: RGB)

    var body: some View {
        TimelineView(.animation(minimumInterval: p > 0.001 && p < 0.999 ? 1.0 / 60 : 1.0 / 30)) { ctx in
            let t = clock ?? ctx.date.timeIntervalSinceReferenceDate
            // The same eased curve that hands the colour to the glow: as the liquid fades out the glow's base fades in under it.
            let resting = 1 - Motion.ss(Motion.inOut3(Motion.clamp01((p - 0.04) / 0.96)), 0.12, 0.62)
            Canvas(rendersAsynchronously: true) { c, size in
                guard resting > 0.01 else { return }
                draw(&c, size: size, t: t, resting: resting)
            }
        }
        .frame(width: 150 * k, height: 110 * k)
        .allowsHitTesting(false)
    }

    private func rgb3(_ c: RGB) -> [Float] { [Float(c.r / 255), Float(c.g / 255), Float(c.b / 255)] }

    private func draw(_ c: inout GraphicsContext, size: CGSize, t: Double, resting: Double) {
        let k = Double(self.k)
        let ox = size.width / 2, oy = size.height / 2
        let b = palette.base, a = palette.accents
        // rx/ry: how far each wanders (points), speed: radians a second, size: radius (points), then the colour.
        let base: [Blob] = [
            (24, 16, 0.95, 0.0, 40, a[2]), (20, 24, -0.75, 1.7, 42, a[1]), (26, 14, 1.15, 3.1, 36, b),
            (16, 22, -1.05, 4.6, 34, b.lighter(0.65)), (22, 20, 0.65, 2.3, 32, a[0]),
        ]
        let q = Motion.inOut3(Motion.at(p, 0.05, 0.6))
        let gw = (92 + 32 * q) * k, gh = (92 - 28 * q) * k
        let corner = (46 - 18 * q) * k
        var pools: [Float] = []
        for blob in base {
            let ang = t * blob.speed + blob.phase
            let x = ox + cos(ang) * blob.rx * k
            let y = oy + sin(ang * 1.31 + blob.phase) * blob.ry * k
            // Each blob also breathes in size, so the edges of the colours keep moving into one another.
            let r = blob.size * k * (0.9 + 0.2 * sin(t * 0.8 + blob.phase * 2))
            pools += [Float(x), Float(y), Float(r)] + rgb3(blob.color)
        }
        let stops = [b.lighter(0.55), b.lighter(0.3), b, b.darker(0.12)].flatMap { rgb3($0) }
        let shader = ShaderLibrary.bundle(.module).liquidOrb(
            .float2(ox, oy), .float2(gw / 2, gh / 2), .float(corner), .float(resting), .float(46 * k),
            .floatArray(stops), .floatArray(pools))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .shader(shader))
    }
}
