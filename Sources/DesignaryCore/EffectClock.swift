import SwiftUI

extension EnvironmentValues {
    /// Freezes every Designary effect at this time, in seconds. For snapshot tests, screenshots and recordings, where two
    /// runs must draw the same picture. `nil` (the default) follows the real clock.
    @Entry public var effectClock: Double? = nil
}

extension View {
    /// Freezes the Designary effects inside this view at `time` seconds; see ``SwiftUI/EnvironmentValues/effectClock``.
    public func effectClock(_ time: Double?) -> some View { environment(\.effectClock, time) }
}
