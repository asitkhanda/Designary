import SwiftUI

/// A colour as 0 to 255 channels, so effects can mix colours cheaply while they draw.
public struct RGB: Equatable, Hashable, Sendable {
    public var r: Double, g: Double, b: Double

    /// From a `0xRRGGBB` value.
    public init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF)
        g = Double((hex >> 8) & 0xFF)
        b = Double(hex & 0xFF)
    }

    /// From channels in 0 to 255.
    public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }

    #if canImport(UIKit)
    /// From a SwiftUI colour, read in the sRGB space as it looks in light mode.
    public init(_ color: Color) {
        var rr: CGFloat = 0, gg: CGFloat = 0, bb: CGFloat = 0, aa: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&rr, green: &gg, blue: &bb, alpha: &aa)
        self.init(r: Double(rr) * 255, g: Double(gg) * 255, b: Double(bb) * 255)
    }
    #endif

    public func color(_ a: Double = 1) -> Color { Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a) }

    /// `t` of the way from this colour to `o`.
    public func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }
    public func lighter(_ t: Double) -> RGB { mix(RGB(r: 255, g: 255, b: 255), t) }
    public func darker(_ t: Double) -> RGB { mix(RGB(r: 0, g: 0, b: 0), t) }

    /// How bright the colour looks, 0 (black) to 1 (white).
    public var luma: Double { 0.2126 * pow(r / 255, 2.2) + 0.7152 * pow(g / 255, 2.2) + 0.0722 * pow(b / 255, 2.2) }
}
