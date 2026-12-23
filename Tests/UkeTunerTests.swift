import XCTest
@testable import UkeTuner

final class UkeTunerTests: XCTestCase {
    private func pluck(_ hz: Double, noise: Double = 0.004) -> [Float] {
        var seed: UInt64 = 42
        var out = [Float]()
        out.reserveCapacity(PitchDetector.windowSize)
        for i in 0..<PitchDetector.windowSize {
            let t: Double = Double(i + 2048) / 48_000
            var s: Double = 0
            for h in 1...8 {
                let n = Double(h)
                let level: Double = pow(n, -1.1) * exp(-t * (1.5 + n * 1.2))
                let stretch: Double = sqrt(1 + 2e-5 * n * n)
                let phase: Double = 2 * Double.pi * n * hz * stretch * t + n * 1.3
                s += level * sin(phase)
            }
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let hiss: Double = Double(seed >> 33) / 2147483648.0 * 2 - 1
            out.append(Float(0.1 * s + noise * hiss))
        }
        return out
    }

    func testDetectsEveryStringNote() throws {
        let detector = PitchDetector(sampleRate: 48_000)
        for midi in 41...76 {
            for cents in [-40.0, 0, 25] {
                let hz = Pitch.hz(Double(midi) + cents / 100, a4: 440)
                let heard = try XCTUnwrap(detector.detect(pluck(hz), minLevel: 0.002, minClarity: 0.85), "missed \(hz) Hz")
                XCTAssertEqual(1200 * log2(heard / hz), 0, accuracy: 5, "wrong at \(hz) Hz")
            }
        }
    }

    func testSilenceIsNotANote() {
        XCTAssertNil(PitchDetector(sampleRate: 48_000).detect([Float](repeating: 0, count: 4096), minLevel: 0.002, minClarity: 0.85))
    }

    func testEOnSecondStringIsTheSafeOne() {
        let p = StringPhysics(size: .concert, lowG: false)
        XCTAssertEqual(p.best(string: 2, pitchClass: 4), 64)
        XCTAssertEqual(p.zone(12), .stop)
        XCTAssertEqual(StringPhysics.pull(12), 4, accuracy: 1e-9)
    }

    func testNoPickEverGoesPastTheLimit() {
        for size in UkeSize.allCases { for low in [false, true] {
            let p = StringPhysics(size: size, lowG: low)
            for i in 0..<4 { for c in 0..<12 {
                let n = p.best(string: i, pitchClass: c)
                XCTAssertEqual(NoteName.pitchClass(n), c)
                XCTAssertLessThanOrEqual(n - p.base[i], 2)
                XCTAssertNotEqual(p.zone(note: n, string: i), .stop)
            } }
        } }
    }

    func testPresetsAreCheckedAgainstTheStrings() {
        let high = StringPhysics(size: .concert, lowG: false), low = StringPhysics(size: .concert, lowG: true)
        XCTAssertNil(high.judge([67, 60, 64, 69]).problem)
        XCTAssertEqual(high.judge([55, 60, 64, 69]).problem, .wrongStrings)
        XCTAssertEqual(low.judge([67, 60, 64, 69]).problem, .tooHigh)
        XCTAssertTrue(high.judge([69, 62, 66, 71]).isTight)
        XCTAssertFalse(StringPhysics(size: .soprano, lowG: false).judge([69, 62, 66, 71]).isTight)
    }

    private func read(_ p: Double, lock: Int?, other: Bool = false) -> Reading.Kind {
        Reading.evaluate(pitch: p, notes: [67, 60, 64, 69], physics: StringPhysics(size: .concert, lowG: false),
                         lock: lock, tolerance: 3, anyNote: false, otherString: other).kind
    }

    func testDialAdvice() {
        XCTAssertEqual(read(64.02, lock: nil), .ok)
        XCTAssertEqual(read(63.8, lock: nil), .low)
        XCTAssertEqual(read(62.6, lock: nil), .ask)
        XCTAssertEqual(read(62.6, lock: 1), .stop)
        XCTAssertEqual(read(60, lock: 3), .ask)
        XCTAssertEqual(read(69, lock: 2, other: true), .ask)
    }

    func testGuidedTuningMovesToTheNextString() {
        let m = TunerModel()
        m.settings = Settings()
        m.pick(Tuning.presets[0])
        XCTAssertEqual(m.lock, 0)
        for _ in 0..<12 { m.hear(392.0) }
        XCTAssertTrue(m.done[0])
        for _ in 0..<20 { m.hear(nil) }
        XCTAssertEqual(m.lock, 1)
        m.pick(Tuning.presets[1])
        XCTAssertNotNil(m.blockMessage)
        XCTAssertEqual(m.tuning.id, "p0")
    }

    func testPluckingTheWrongStringAsks() {
        let m = TunerModel()
        m.settings = Settings()
        m.toggleLock(2)
        for _ in 0..<8 { m.hear(440) }
        XCTAssertEqual(m.reading.kind, .ask)
        XCTAssertFalse(m.done[2])
    }

    func testWindingUpAStringStops() {
        let m = TunerModel()
        m.settings = Settings()
        m.toggleLock(2)
        for step in 0...60 { m.hear(Pitch.hz(64 + Double(step) * 0.05, a4: 440)) }
        XCTAssertEqual(m.reading.kind, .stop)
    }

    func testCustomTuningCanBeAddedEditedAndDeleted() {
        let m = TunerModel()
        m.settings = Settings()
        m.addTuning()
        m.draft?.name = "Mine"
        m.draft?.notes[1] = 62
        m.saveDraft()
        XCTAssertEqual(m.tuning.name, "Mine")
        XCTAssertEqual(m.tuning.notes, [67, 62, 64, 69])
        m.edit(m.tuning)
        XCTAssertNotNil(m.draft?.id)
        m.deleteDraft()
        XCTAssertTrue(m.settings.mine.isEmpty)
        XCTAssertEqual(m.tuning.id, "p0")
    }
}
