@_exported import DesignaryCore
import QuartzCore
import SwiftUI

/// Where the button sits, so the glow's bright core and the newest moment of the voice rise from behind it.
public struct GlowAnchor: Equatable, Sendable {
    /// Distance in points from the glow's bottom edge (the screen edge) to the middle of the button.
    /// The default, 96, suits a phone with a home indicator: 34 pt inset + 20 pt padding + half of the 84 pt button.
    public var centerFromBottom: CGFloat
    /// Where the button is across the width, 0 (leading) to 1 (trailing). Used by the bottom strip; a side panel
    /// takes its position from `centerFromBottom` instead.
    public var horizontal: Double

    public init(centerFromBottom: CGFloat = 96, horizontal: Double = 0.5) {
        self.centerFromBottom = centerFromBottom
        self.horizontal = horizontal
    }

    public static let `default` = GlowAnchor()
}

/// The voice glow: soft light along the bottom of the screen (or, on a tablet held sideways, in a panel at one side) that
/// answers the voice. Put it behind your controls.
///
/// The glow is light, not paint. It is built from four soft layers, all translucent so the page shows through:
///
/// * **The base**: the palette's base colour, strongest at the screen edge and fading out upward. Never a solid band.
/// * **The wash**: four huge pools, one per accent, that drift slowly sideways, each answering a slightly different moment
///   of the voice.
/// * **The rays**: five to nine wide, faint rays whose heights follow the voice. The middle ray is the newest moment and
///   older moments spread out to the sides, so the rise and fall of the speech can be seen. Their colour follows pitch.
/// * **The core**: a bright, slightly whitened light low in the middle, behind the button, that swells with the voice.
///
/// In dark mode the layers add up like real light; in light mode they are tints laid over the page. A faint grain keeps
/// the gradients from banding. It is painted by a Metal shader in one pass, off the main thread.
///
/// It arrives the way a system voice glow does: as progress goes 0 to 1 the colour creeps in from the two sides and
/// rises up from the bottom edge, easing in and settling; reversed, it eases back out.
///
///     GlowBackdrop(palette: .blue, trace: trace, isListening: isListening, height: 280)
///         .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
///         .ignoresSafeArea(edges: .bottom)
///
/// Feed `trace` from your audio callback with ``VoiceTrace/push(level:hz:at:)``, using `CACurrentMediaTime()` as the clock.
public struct GlowBackdrop: View {
    private let palette: GlowPalette
    private let trace: VoiceTrace
    private let progress: Double
    private let timing: Animation?
    private let height: CGFloat
    private let anchor: GlowAnchor
    private let vertical: Bool
    private let waveLeading: Bool
    private let simulate: Bool

    /// With the built-in timing: the glow takes 1.3 s to arrive and 1.3 / 1.1 s to leave, linearly, as the effect was designed.
    /// - Parameters:
    ///   - palette: The five colours.
    ///   - trace: The voice history this glow draws.
    ///   - isListening: Whether the glow is in.
    ///   - height: Height of the glow's frame. For a side panel, the full height of the panel.
    ///   - anchor: Where the button sits.
    ///   - vertical: True when the glow fills a tall side panel rather than a strip along the bottom; the wave then runs down the inner edge.
    ///   - waveLeading: In a side panel, whether the wave is on the leading edge (the panel is on the trailing side of the screen).
    ///   - simulate: Play a made-up voice into `trace`, to show the effect without a microphone.
    public init(palette: GlowPalette, trace: VoiceTrace, isListening: Bool, height: CGFloat, anchor: GlowAnchor = .default,
                vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false) {
        self.palette = palette
        self.trace = trace
        self.progress = isListening ? 1 : 0
        self.timing = .linear(duration: isListening ? Motion.timeline : Motion.timeline / Motion.reverseSpeed)
        self.height = height
        self.anchor = anchor
        self.vertical = vertical
        self.waveLeading = waveLeading
        self.simulate = simulate
    }

    /// With raw progress, for custom control: 0 is resting (nothing drawn), 1 is fully in. Animate it yourself; this
    /// initialiser adds no animation of its own, and the value is animatable.
    public init(palette: GlowPalette, trace: VoiceTrace, progress: Double, height: CGFloat, anchor: GlowAnchor = .default,
                vertical: Bool = false, waveLeading: Bool = true, simulate: Bool = false) {
        self.palette = palette
        self.trace = trace
        self.progress = progress
        self.timing = nil
        self.height = height
        self.anchor = anchor
        self.vertical = vertical
        self.waveLeading = waveLeading
        self.simulate = simulate
    }

    public var body: some View {
        GlowLayer(p: progress, trace: trace, palette: palette, simulate: simulate, vertical: vertical,
                  waveLeading: waveLeading, glowH: height, anchor: anchor)
            .animation(timing, value: progress)
    }
}

struct GlowLayer: View, Animatable {
    var p: Double
    let trace: VoiceTrace
    let palette: GlowPalette
    let simulate: Bool
    let vertical: Bool
    let waveLeading: Bool
    let glowH: CGFloat
    let anchor: GlowAnchor
    @Environment(\.colorScheme) private var scheme
    @Environment(\.effectClock) private var clock

    nonisolated var animatableData: Double {
        get { p }
        set { p = newValue }
    }

    var body: some View {
        // Full speed only while the colour is moving in or out; once it settles, half the frames are plenty for soft blurred colour.
        TimelineView(.animation(minimumInterval: p > 0.001 && p < 0.999 ? 1.0 / 60 : 1.0 / 30)) { ctx in
            let t = clock ?? ctx.date.timeIntervalSinceReferenceDate
            let now = clock ?? CACurrentMediaTime()
            let _ = simulateIfNeeded(now)
            GeometryReader { geo in
                content(w: geo.size.width, t: t, now: now)
            }
        }
        .frame(height: glowH)
        .allowsHitTesting(false)
    }

    private func simulateIfNeeded(_ now: Double) {
        if simulate { trace.simulate(at: now) }
    }

    // MARK: Drawing

    private func content(w: CGFloat, t: Double, now: Double) -> some View {
        // Drawn on a background thread, so painting never holds up the main thread that feeds the microphone.
        let dark = scheme == .dark
        let p = self.p, vertical = self.vertical, waveLeading = self.waveLeading, glowH = self.glowH, anchor = self.anchor
        let palette = self.palette, trace = self.trace
        return Canvas(rendersAsynchronously: true) { c, size in
            let W = Double(w), H = Double(glowH)
            // The strip is drawn as if it were along the bottom, L long and D deep, with the wave at y = 0 and the base colour at y = D.
            // A side panel is the same drawing turned on its side.
            let L = vertical ? H : W, D = vertical ? W : H
            // The glow comes in from the sides and up from the bottom: the sides arrive first and the middle follows, while the
            // whole strip rises into place. Both ease in at the start and settle at the end, and run backwards on the way out.
            let e = Motion.inOut3(Motion.clamp01((p - 0.04) / 0.96))
            guard e > 0.002 else { return }
            // Where the button is: along the strip, and how far it is from the screen edge.
            let fromBottom = Double(anchor.centerFromBottom)
            let focus = vertical ? min(0.95, max(0.05, (H - fromBottom) / L)) : min(0.95, max(0.05, anchor.horizontal))
            let oy = D - fromBottom
            let side = Motion.ss(e, 0.0, 0.5), middle = Motion.ss(e, 0.12, 0.62)
            let foot = vertical ? min(D - 20, D * 0.5 + 64) : min(D - 12, oy + 30)
            let painter = GlowPainter(palette: palette, trace: trace, vertical: vertical)
            c.drawLayer { l in
                if vertical {
                    l.concatenate(CGAffineTransform(a: 0, b: 1, c: waveLeading ? 1 : -1, d: 0, tx: waveLeading ? 0 : W, ty: 0))
                }
                l.clipToLayer { m in
                    m.fill(Path(CGRect(x: -40, y: -40, width: L + 80, height: D + 80)), with: .linearGradient(
                        Gradient(stops: [
                            .init(color: .white.opacity(side), location: 0), .init(color: .white.opacity(middle), location: 0.5), .init(color: .white.opacity(side), location: 1),
                        ]),
                        startPoint: .zero, endPoint: CGPoint(x: L, y: 0)))
                }
                l.translateBy(x: 0, y: (1 - Motion.ss(e, 0.0, 0.6)) * (D - foot + 70))
                painter.strip(&l, L: L, D: D, focus: focus, t: t, now: now, dark: dark)
            }
        }
    }
}

/// Works out the voice-dependent shapes of the glow on the CPU and hands them to the GPU, which paints the whole strip in one pass.
struct GlowPainter {
    let palette: GlowPalette
    let trace: VoiceTrace
    let vertical: Bool

    /// The palette's accent colours: low voices lean to the first, high voices to the last.
    private func pitchColour(_ pitch: Double, _ offset: Double) -> RGB {
        let a = palette.accents
        let x = max(0, min(2.999, (0.5 + 0.5 * pitch) * 3 + offset))
        let i = Int(x), f = x - Double(i)
        return a[i].mix(a[i + 1], f * f * (3 - 2 * f))
    }

    /// How high a ray reaches, 0 to 1, for the voice `age` seconds ago: loudness gives it light, and a higher pitch lifts it.
    private func lift(age: Double, now: Double) -> Double {
        let r = trace.reading(age: age, now: now)
        let voiced = Motion.ss(r.energy, 0.06, 0.3)
        return max(0, min(1, r.energy * 1.3 * (0.6 + 0.4 * r.pitch * voiced)))
    }

    private func rgb3(_ c: RGB) -> [Float] { [Float(c.r / 255), Float(c.g / 255), Float(c.b / 255)] }

    /// The strip is airy: a light, translucent base, and every palette colour given room to show.
    func strip(_ c: inout GraphicsContext, L: Double, D: Double, focus: Double, t: Double, now: Double, dark: Bool) {
        let b = palette.base
        let accents = palette.accents
        let voice = trace.reading(age: 0, now: now).energy
        let area = Path(CGRect(x: -80, y: -40, width: L + 160, height: D + 80))

        // The wash: one pool for each of the four colours, answering slightly different moments of the voice.
        var pools: [Float] = []
        for k in 0..<4 {
            let bloom = lift(age: Double([2, 0, 1, 3][k]) * 0.35, now: now)
            let strength = (dark ? 0.62 : 0.5) * (0.5 + 0.8 * bloom) + (dark ? 0.08 : 0.06) * voice
            let f = (Double(k) + 0.5) / 4
            let x = L * (f + 0.07 * sin(t * 0.13 + Double(k) * 1.9))
            let y = D * (0.9 + 0.04 * sin(t * 0.17 + Double(k) * 2.3))
            pools += [Float(x), Float(y), Float(L * 0.3), Float(D * 0.66)] + rgb3(accents[k]) + [Float(strength)]
        }

        // The rays: the newest moment is at the anchor; older moments spread to the sides.
        var rays: [Float] = []
        let n = max(5, min(9, Int(L / 62)))
        for i in 0..<n {
            let f = (Double(i) + 0.5) / Double(n)
            let age = abs(f - focus) / max(focus, 1 - focus) * 1.4
            let flick = 0.9 + 0.1 * sin(t * 2.1 + Double(i) * 1.7)
            let idle = 0.28 + 0.05 * sin(t * 0.7 + Double(i) * 1.3)
            let h = D * min(0.96, idle + 0.78 * lift(age: age, now: now) * flick)
            let x = L * f + L * 0.02 * sin(t * 0.3 + Double(i))
            let width = L / Double(n) * (vertical ? 1.15 : 0.9)
            let moment = trace.reading(age: age, now: now)
            let strength = lift(age: age, now: now)
            let col = b.mix(pitchColour(moment.pitch, (f - 0.5) * 0.6), 0.45 + 0.55 * strength)
            let tip = col.lighter(dark ? 0.22 : 0.12)
            let a = (dark ? 0.5 : 0.36) + (dark ? 0.3 : 0.22) * strength
            rays += [Float(x), Float(h), Float(width)] + rgb3(col) + rgb3(tip) + [Float(a)]
        }

        // The core.
        let coreR = D * (0.62 + 0.28 * voice)
        let hot = b.lighter(dark ? 0.72 : 0.6)
        let now0 = trace.reading(age: 0, now: now)
        let glow = pitchColour(now0.pitch, 0).mix(b, 0.35 - 0.25 * voice).lighter(0.15)
        let hotA = (dark ? 0.6 : 0.45) * (0.75 + 0.25 * voice), glowA = dark ? 0.32 : 0.26

        let shader = ShaderLibrary.bundle(.module).glowStrip(
            .float2(L, D), .float(dark ? 1 : 0), .float3(Float(b.r / 255), Float(b.g / 255), Float(b.b / 255)), .float(dark ? 0.5 : 0.42),
            .floatArray(pools), .floatArray(rays),
            .float4(Float(L * focus), Float(D * 1.02), Float(coreR * 1.7), Float(coreR)),
            .float4(Float(hot.r / 255), Float(hot.g / 255), Float(hot.b / 255), Float(hotA)),
            .float4(Float(glow.r / 255), Float(glow.g / 255), Float(glow.b / 255), Float(glowA)),
            .float(dark ? 0.05 : 0.04))
        c.fill(area, with: .shader(shader))
    }
}
