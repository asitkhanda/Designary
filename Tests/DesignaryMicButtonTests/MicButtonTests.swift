import Testing
import SwiftUI
import UIKit
@testable import DesignaryMicButton

@MainActor
@Suite struct MicButtonTests {
    private func pixels(_ img: UIImage) -> (w: Int, h: Int, px: [UInt8]) {
        let cg = img.cgImage!
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (w, h, px)
    }

    private func liquid(_ palette: GlowPalette, p: Double, k: CGFloat, scale: CGFloat, dark: Bool = true, name: String? = nil) -> UIImage? {
        let view = LiquidOrb(p: p, palette: palette, k: k)
            .effectClock(2.0)
            .background(dark ? Color.black : Color.white)
            .environment(\.colorScheme, dark ? .dark : .light)
        let r = ImageRenderer(content: view)
        r.scale = scale
        let img = r.uiImage
        if let name, let img, let dir = ProcessInfo.processInfo.environment["DESIGNARY_SNAPSHOT_DIR"] {
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try? img.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
        return img
    }

    @Test func shaderAndGlyphAssetsAreInTheModuleBundle() {
        #expect(Bundle.module.url(forResource: "default", withExtension: "metallib") != nil)
        for n in ["blue", "green", "yellow", "orange", "red", "berry", "inkLight", "inkDark"] {
            #expect(!KubaiFrames.frames(named: "ki-mic-\(n)").isEmpty, "missing frames for \(n)")
        }
        #expect(KubaiFrames.frames(named: "ki-mic-blue").count == 13)
    }

    @Test func glyphChoice() {
        #expect(KubaiMicGlyph.assetName(for: .green) == "ki-mic-green")
        #expect(KubaiMicGlyph.assetName(for: .berry) == "ki-mic-berry")
        #expect(KubaiMicGlyph.assetName(for: GlowPalette(base: 0x101010, accents: (1, 2, 3, 4))) == "ki-mic-inkLight")
        #expect(KubaiMicGlyph.assetName(for: GlowPalette(base: 0xF0F0F0, accents: (1, 2, 3, 4))) == "ki-mic-inkDark")
    }

    /// Defect 2: the body used to be hard-wired to a 92 pt circle. At twice the size the same drawing must come out twice as big.
    @Test func liquidScalesWithSize() throws {
        let small = try #require(liquid(.blue, p: 0, k: 1, scale: 1, name: "liquid-blue-k1"))
        let big = try #require(liquid(.blue, p: 0, k: 2, scale: 0.5, name: "liquid-blue-k2-half"))
        let a = pixels(small), b = pixels(big)
        #expect(a.w == b.w && a.h == b.h)
        var diff = 0.0
        for i in 0..<(a.w * a.h * 4) { diff += abs(Double(a.px[i]) - Double(b.px[i])) }
        let mean = diff / Double(a.w * a.h * 4)
        #expect(mean < 3, "k=2 at half scale should match k=1, mean channel difference \(mean)")
    }

    @Test func liquidIsACircleAtRestAndFadesAway() throws {
        let rest = pixels(try #require(liquid(.blue, p: 0, k: 1, scale: 1)))
        let c = (rest.h / 2 * rest.w + rest.w / 2) * 4
        #expect(rest.px[c + 2] > 100, "centre should be blue liquid")
        #expect(rest.px[3] == 255)  // background is opaque; the corner stays black, no liquid there
        #expect(rest.px[0] < 3 && rest.px[1] < 3 && rest.px[2] < 3)
        let gone = pixels(try #require(liquid(.blue, p: 1, k: 1, scale: 1)))
        #expect(gone.px[c + 2] < 3, "once listening the liquid is gone")
    }

    @Test func liquidTurnsIntoAPill() throws {
        let rest = pixels(try #require(liquid(.green, p: 0, k: 1, scale: 1)))
        let mid = pixels(try #require(liquid(.green, p: 0.45, k: 1, scale: 1, name: "liquid-green-mid")))
        // The body is a 92 pt circle and the shape it is clipped to shrinks in height (92 to 64 pt) as it opens into the pill,
        // so a point 40 pt below the middle is liquid at rest and gone by the time the pill is mostly formed.
        func lit(_ s: (w: Int, h: Int, px: [UInt8]), dy: Int) -> Bool {
            let i = ((s.h / 2 + dy) * s.w + s.w / 2) * 4
            return Int(s.px[i]) + Int(s.px[i + 1]) + Int(s.px[i + 2]) > 30
        }
        #expect(lit(rest, dy: 40))
        #expect(!lit(mid, dy: 40))
        #expect(lit(mid, dy: 20))
    }
}
