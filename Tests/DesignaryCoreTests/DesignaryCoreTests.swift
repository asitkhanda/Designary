import Testing
import Foundation
@testable import DesignaryCore

private func sine(_ hz: Double, rate: Double, count: Int, amp: Float = 0.3, harmonics: Bool = true) -> [Float] {
    (0..<count).map { i in
        let t = Double(i) / rate
        var v = sin(2 * .pi * hz * t)
        if harmonics { v += 0.5 * sin(4 * .pi * hz * t) + 0.25 * sin(6 * .pi * hz * t) }
        return amp * Float(v / (harmonics ? 1.75 : 1))
    }
}

@Suite struct PitchDetectorTests {
    @Test(arguments: [16000.0, 44100.0, 48000.0], [100.0, 130.0, 220.0, 300.0])
    func detectsSineAtAnyRate(rate: Double, hz: Double) throws {
        let d = PitchDetector(sampleRate: rate)
        let found = try #require(d.hz(sine(hz, rate: rate, count: d.window + 500)))
        #expect(abs(found - hz) / hz < 0.01, "expected \(hz), got \(found) at \(rate)")
    }

    @Test func pureSineWorks() throws {
        let d = PitchDetector(sampleRate: 48000)
        let found = try #require(d.hz(sine(180, rate: 48000, count: d.window, harmonics: false)))
        #expect(abs(found - 180) < 2)
    }

    @Test func silenceAndShortBuffersAreNil() {
        let d = PitchDetector(sampleRate: 16000)
        #expect(d.hz([Float](repeating: 0, count: 2000)) == nil)
        #expect(d.hz(sine(150, rate: 16000, count: d.window - 1)) == nil)
    }

    @Test func noiseIsUnvoiced() {
        var g = SystemRandomNumberGenerator()
        let noise = (0..<4000).map { _ in Float.random(in: -0.3...0.3, using: &g) }
        #expect(PitchDetector(sampleRate: 16000).hz(noise) == nil)
    }

    @Test func customRangeIsRespected() throws {
        // A 500 Hz tone is outside the speech default, but found when the range allows it.
        let tone = sine(500, rate: 16000, count: 2000)
        let wide = PitchDetector(sampleRate: 16000, minHz: 200, maxHz: 800)
        let found = try #require(wide.hz(tone))
        #expect(abs(found - 500) < 5)
    }

    @Test func windowIsRaisedToFitLowestPitch() {
        let d = PitchDetector(sampleRate: 48000, minHz: 50, maxHz: 400, window: 100)
        #expect(d.window >= 2 * Int((48000.0 / 50).rounded()) + 2)
    }

    @Test func defaultsAt16k() {
        #expect(PitchDetector().window == 768)
    }
}

@Suite struct PaletteTests {
    @Test func presetsHaveExpectedValues() {
        #expect(GlowPalette.blue.base == RGB(0x0652DD))
        #expect(GlowPalette.blue.accents == [RGB(0x1E3799), RGB(0x3867D6), RGB(0x3742FA), RGB(0xA55EEA)])
        #expect(GlowPalette.berry.accent4 == RGB(0xE66767))
        #expect(GlowPalette.presets.count == 6)
    }

    @Test func onlyYellowIsLightAmongPresets() {
        let light = GlowPalette.presets.map(\.isLight)
        #expect(light == [false, false, true, false, false, false])
    }

    @Test func lightnessFollowsBaseLuminance() {
        let white = GlowPalette(base: 0xFFFFFF, accents: (0xEEEEEE, 0xDDDDDD, 0xCCCCCC, 0xBBBBBB))
        let black = GlowPalette(base: 0x000000, accents: (0x111111, 0x222222, 0x333333, 0x444444))
        #expect(white.isLight && !black.isLight)
        #expect(RGB(0xFFFFFF).luma > 0.99 && RGB(0).luma == 0)
    }

    @Test func fourAccentsAlwaysAndInOrder() {
        let p = GlowPalette(base: 1, accents: (2, 3, 4, 5))
        #expect(p.accents == [RGB(2), RGB(3), RGB(4), RGB(5)])
    }

    @Test func rgbHexAndMix() {
        let c = RGB(0x336699)
        #expect(c.r == 0x33 && c.g == 0x66 && c.b == 0x99)
        #expect(RGB(0).mix(RGB(0xFFFFFF), 0.5).r == 127.5)
        #expect(c.lighter(1) == RGB(0xFFFFFF) && c.darker(1) == RGB(0))
    }
}

@Suite struct VoiceTraceTests {
    @Test func emptyReadsZero() {
        let r = VoiceTrace().reading(age: 0, now: 5)
        #expect(r.pitch == 0 && r.energy == 0)
    }

    @Test func loudnessRisesFastAndFallsSlow() {
        let v = VoiceTrace()
        v.push(level: 1, hz: nil, at: 0)
        let up = v.reading(age: 0, now: 0).energy
        #expect(abs(up - 0.7) < 1e-9)
        v.push(level: 0, hz: nil, at: 0.04)
        #expect(abs(v.reading(age: 0, now: 0.04).energy - 0.7 * 0.82) < 1e-9)
    }

    @Test func pitchIsRelativeToSpeakersOwnMiddle() {
        let v = VoiceTrace()
        for i in 0..<200 { v.push(level: 0.5, hz: 120, at: Double(i) * 0.04) }
        #expect(abs(v.reading(age: 0, now: 7.96).pitch) < 0.05)  // steady pitch sits in the middle
        v.push(level: 0.5, hz: 120 * pow(2, 4.0 / 12), at: 8.0)  // up four semitones
        #expect(v.reading(age: 0, now: 8.0).pitch > 0.3)
    }

    @Test func interpolatesAndTrimsHistory() {
        let v = VoiceTrace()
        v.push(level: 1, hz: nil, at: 0)
        v.push(level: 1, hz: nil, at: 1)
        let mid = v.reading(age: 0.5, now: 1).energy
        let a = v.reading(age: 1, now: 1).energy, b = v.reading(age: 0, now: 1).energy
        #expect(abs(mid - (a + b) / 2) < 1e-9)
        for i in 0..<400 { v.push(level: 0.2, hz: nil, at: 2 + Double(i) * 0.04) }
        // Readings older than the retained history clamp to the oldest sample instead of failing.
        _ = v.reading(age: 100, now: 18)
    }

    @Test func resetClears() {
        let v = VoiceTrace()
        v.push(level: 1, hz: 150, at: 0)
        v.reset()
        #expect(v.reading(age: 0, now: 0).energy == 0)
    }

    @Test func simulateProducesVoice() {
        let v = VoiceTrace()
        var t = 0.0
        var peak = 0.0
        while t < 20 { v.simulate(at: t); peak = max(peak, v.reading(age: 0, now: t).energy); t += 0.016 }
        #expect(peak > 0.3)
    }
}

@Suite struct MotionTests {
    @Test func easingEndpoints() {
        for f in [Motion.inOut2, Motion.inOut3, Motion.out2] { #expect(f(0) == 0 && abs(f(1) - 1) < 1e-12) }
        #expect(Motion.ss(0.5, 0, 1) == 0.5 && Motion.ss(-1, 0, 1) == 0 && Motion.ss(2, 0, 1) == 1)
    }

    @Test func stagedTimeline() {
        #expect(Motion.at(0, 0.1, 0.3) == 0)
        #expect(Motion.at(1, 0.1, 0.3) == 1)
        #expect(abs(Motion.at(0.5, 0, 0.9) - 0.5) < 1e-12)
    }

    @Test func levelFollowerRisesFasterThanItFalls() {
        let f = LevelFollower()
        let up = f.step(target: 1, now: 0.016)
        let g = LevelFollower()
        _ = g.step(target: 1, now: 0.016)
        for i in 2...200 { _ = g.step(target: 1, now: Double(i) * 0.016) }
        let before = g.value
        let down = g.step(target: 0, now: 201 * 0.016)
        #expect(up > 0.2)
        #expect(before - down < up)
        #expect(f.step(target: 0.5, now: 0.016) == f.value)  // same timestamp: no change
    }
}
