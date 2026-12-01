import SwiftUI

/// The five colours an effect is drawn in: a **base**, which holds still along the edge of the screen, and exactly four
/// **accents**, which drift through the soft part of the glow.
///
/// The count is fixed by the type: the initialiser takes a four-element tuple, so a wrong number of accents does not compile.
///
///     GlowPalette(base: 0x0652DD, accents: (0x1E3799, 0x3867D6, 0x3742FA, 0xA55EEA))
public struct GlowPalette: Equatable, Hashable, Sendable {
    public var base: RGB
    public var accent1: RGB, accent2: RGB, accent3: RGB, accent4: RGB

    public init(base: RGB, accents: (RGB, RGB, RGB, RGB)) {
        self.base = base
        (accent1, accent2, accent3, accent4) = accents
    }

    /// From `0xRRGGBB` values.
    public init(base: UInt32, accents: (UInt32, UInt32, UInt32, UInt32)) {
        self.init(base: RGB(base), accents: (RGB(accents.0), RGB(accents.1), RGB(accents.2), RGB(accents.3)))
    }

    #if canImport(UIKit)
    /// From SwiftUI colours.
    public init(base: Color, accents: (Color, Color, Color, Color)) {
        self.init(base: RGB(base), accents: (RGB(accents.0), RGB(accents.1), RGB(accents.2), RGB(accents.3)))
    }
    #endif

    public var accents: [RGB] { [accent1, accent2, accent3, accent4] }

    /// Luma above which the base counts as light. Between the brightest dark preset (Orange, about 0.36) and Yellow (about 0.47).
    public static let lightLumaThreshold = 0.42

    /// True where the glow is bright enough that white controls on it would be hard to read. Derived from the base colour.
    public var isLight: Bool { base.luma > Self.lightLumaThreshold }

    /// The colour of bars and icons drawn over the glow: near-black on a light base, white otherwise.
    public var ink: Color { isLight ? Color(white: 0.08) : .white }
}

extension GlowPalette {
    public static let blue = GlowPalette(base: 0x0652DD, accents: (0x1E3799, 0x3867D6, 0x3742FA, 0xA55EEA))
    public static let green = GlowPalette(base: 0x10AC84, accents: (0x00B894, 0x2ED573, 0x3AE374, 0x0ABDE3))
    public static let yellow = GlowPalette(base: 0xFFD32A, accents: (0xFFF200, 0xF1C40F, 0xFFB142, 0xFF7F50))
    public static let orange = GlowPalette(base: 0xFF793F, accents: (0xE58E26, 0xFA8231, 0xE15F41, 0xFF5E8A))
    public static let red = GlowPalette(base: 0xFF5252, accents: (0xD63031, 0xEB2F06, 0xE84118, 0xFF9F43))
    public static let berry = GlowPalette(base: 0xB33771, accents: (0x6F1E51, 0xD980FA, 0xD6A2E8, 0xE66767))

    /// The six built-in presets, in order.
    public static let presets: [GlowPalette] = [.blue, .green, .yellow, .orange, .red, .berry]
}
