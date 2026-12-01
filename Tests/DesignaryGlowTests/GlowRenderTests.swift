import Testing
import SwiftUI
import UIKit
import QuartzCore
@testable import DesignaryGlow

/// Renders the glow offscreen and looks at the pixels, so a missing shader library or a broken pass shows up as a failure.
@MainActor
@Suite struct GlowRenderTests {
    private func render(_ palette: GlowPalette, progress: Double, scheme: ColorScheme, vertical: Bool = false) -> UIImage? {
        let trace = VoiceTrace()
        var t = CACurrentMediaTime() - 4
        while t < CACurrentMediaTime() { trace.simulate(at: t); t += 0.04 }
        let size = vertical ? CGSize(width: 320, height: 640) : CGSize(width: 390, height: 300)
        let view = GlowBackdrop(palette: palette, trace: trace, progress: progress, height: size.height, vertical: vertical)
            .frame(width: size.width, height: size.height)
            .background(scheme == .dark ? Color.black : Color.white)
            .environment(\.colorScheme, scheme)
        let r = ImageRenderer(content: view)
        r.scale = 1
        return r.uiImage
    }

    private func meanColour(_ img: UIImage) -> (r: Double, g: Double, b: Double) {
        let cg = img.cgImage!
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var r = 0.0, g = 0.0, b = 0.0
        for i in 0..<(w * h) { r += Double(px[i * 4]); g += Double(px[i * 4 + 1]); b += Double(px[i * 4 + 2]) }
        let n = Double(w * h)
        return (r / n, g / n, b / n)
    }

    private func save(_ img: UIImage, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["DESIGNARY_SNAPSHOT_DIR"] else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? img.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }

    @Test func shaderLibraryIsInTheModuleBundle() {
        #expect(Bundle.module.url(forResource: "default", withExtension: "metallib") != nil)
    }

    @Test func darkGlowPaintsColourOnBlack() throws {
        let img = try #require(render(.blue, progress: 1, scheme: .dark))
        save(img, "blue-dark-listening")
        let m = meanColour(img)
        #expect(m.b > 20, "blue glow should lift the blue channel off black, got \(m)")
        #expect(m.b > m.r)
    }

    @Test func lightGlowTintsWhite() throws {
        let img = try #require(render(.orange, progress: 1, scheme: .light))
        save(img, "orange-light-listening")
        let m = meanColour(img)
        #expect(m.b < 250, "orange tint should pull blue down from white, got \(m)")
        #expect(m.r > m.b)
    }

    @Test func restingDrawsNothing() throws {
        let img = try #require(render(.blue, progress: 0, scheme: .dark))
        let m = meanColour(img)
        #expect(m.r < 1 && m.g < 1 && m.b < 1)
    }

    @Test func sidePanelRenders() throws {
        let img = try #require(render(.green, progress: 1, scheme: .dark, vertical: true))
        save(img, "green-dark-vertical")
        let m = meanColour(img)
        #expect(m.g > 10)
    }
}
