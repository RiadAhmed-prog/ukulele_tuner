import Foundation

// Notes are MIDI numbers: 69 is A4 (440 Hz) and each step of 1 is a semitone.

enum NoteName {
    static let sharps = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    static let flats = ["C", "D♭", "D", "E♭", "E", "F", "G♭", "G", "A♭", "A", "B♭", "B"]
    static func pitchClass(_ midi: Int) -> Int { ((midi % 12) + 12) % 12 }
    static func octave(_ midi: Int) -> Int { Int(floor(Double(midi) / 12)) - 1 }
}

enum Pitch {
    static func hz(_ midi: Double, a4: Double) -> Double { a4 * pow(2, (midi - 69) / 12) }
    static func midi(_ hz: Double, a4: Double) -> Double { 69 + 12 * log2(hz / a4) }
}

enum UkeSize: String, Codable, CaseIterable { case soprano = "Soprano", concert = "Concert", tenor = "Tenor", baritone = "Baritone" }

struct Tuning: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var notes: [Int]          // string 4 first, string 1 last
    var isMine: Bool { id.hasPrefix("m") }

    static let presets = [
        Tuning(id: "p0", name: "Standard", notes: [67, 60, 64, 69]),
        Tuning(id: "p1", name: "Low G", notes: [55, 60, 64, 69]),
        Tuning(id: "p2", name: "Baritone", notes: [50, 55, 59, 64]),
        Tuning(id: "p3", name: "D tuning", notes: [69, 62, 66, 71]),
        Tuning(id: "p4", name: "Half step down", notes: [66, 59, 63, 68]),
        Tuning(id: "p5", name: "Slack key", notes: [67, 60, 64, 67]),
    ]
}

/// What the fitted strings can take.
///
/// A string's pitch is f = (1 / 2L) * sqrt(T / mu). L and mu are fixed once a string is on the
/// ukulele, so the pull T grows with f squared. Everything here is measured against the note
/// each string is made for.
struct StringPhysics: Equatable {
    enum Zone { case stop, tight, ok, loose, floppy
        var word: String {
            switch self {
            case .stop: return "May snap"
            case .tight: return "Tight"
            case .ok: return "Safe"
            case .loose: return "Loose"
            case .floppy: return "Floppy"
            }
        }
    }
    enum Problem { case tooHigh, wrongStrings }
    struct Verdict { var problem: Problem?; var text: String; var isTight = false }

    let base: [Int]
    let comfortable: Int

    init(size: UkeSize, lowG: Bool) {
        if size == .baritone { base = [50, 55, 59, 64] } else { base = [lowG ? 55 : 67, 60, 64, 69] }
        comfortable = size == .soprano ? 2 : 1
    }

    /// Pull compared with normal. 1 is normal, 4 is an octave too high.
    static func pull(_ semitones: Double) -> Double { pow(2, semitones / 6) }

    func zone(_ semitones: Int) -> Zone {
        if semitones >= 3 { return .stop }
        if semitones > comfortable { return .tight }
        if semitones >= -4 { return .ok }
        return semitones >= -7 ? .loose : .floppy
    }
    func zone(note: Int, string i: Int) -> Zone { zone(note - base[i]) }

    /// The one octave of a letter that lies from 9 semitones below to 2 above the string's own note.
    func best(string i: Int, pitchClass c: Int) -> Int {
        let low = base[i] - 9
        return low + NoteName.pitchClass(c - low)
    }

    func judge(_ notes: [Int]) -> Verdict {
        let zones = notes.indices.map { zone(note: notes[$0], string: $0) }
        func first(_ z: Zone) -> String { "string \(4 - (zones.firstIndex(of: z) ?? 0))" }
        if zones.contains(.stop) { return Verdict(problem: .tooHigh, text: "Not safe: \(first(.stop)) may snap") }
        if notes.indices.contains(where: { notes[$0] - base[$0] < -9 }) { return Verdict(problem: .wrongStrings, text: "Needs different strings") }
        if zones.contains(.tight) { return Verdict(problem: nil, text: "Tight. Go slowly", isTight: true) }
        if zones.contains(.floppy) { return Verdict(problem: nil, text: "Safe, but \(first(.floppy)) is floppy") }
        if zones.contains(.loose) { return Verdict(problem: nil, text: "Safe, but a bit loose") }
        return Verdict(problem: nil, text: "Safe for your strings")
    }

    /// The string where this note is most comfortable, other than `i`.
    func betterString(for note: Int, than i: Int) -> Int? {
        func distance(_ j: Int) -> Int { abs(best(string: j, pitchClass: note) - base[j]) }
        return base.indices
            .filter { $0 != i && zone(note: best(string: $0, pitchClass: note), string: $0) == .ok }
            .min { distance($0) < distance($1) }
    }
}

/// What the dial should say about one heard pitch.
struct Reading: Equatable {
    enum Kind { case idle, ok, low, high, stop, ask }
    var kind: Kind
    var string: Int
    var target: Int
    var cents: Int

    static func evaluate(pitch: Double?, notes: [Int], physics: StringPhysics, lock: Int?, tolerance: Int, anyNote: Bool, otherString: Bool) -> Reading {
        guard let p = pitch else { return Reading(kind: .idle, string: lock ?? 0, target: notes[lock ?? 0], cents: 0) }
        if anyNote {
            let target = Int(p.rounded()), cents = Int(((p - Double(target)) * 100).rounded())
            return Reading(kind: abs(cents) <= tolerance ? .ok : cents < 0 ? .low : .high, string: 0, target: target, cents: cents)
        }
        let i = lock ?? notes.indices.min { abs(p - Double(notes[$0])) < abs(p - Double(notes[$1])) } ?? 0
        let cents = Int(((p - Double(notes[i])) * 100).rounded())
        var kind: Kind = abs(cents) <= tolerance ? .ok : cents < 0 ? .low : .high
        if kind != .ok {
            let over = p - Double(physics.base[i])
            if otherString { kind = .ask }
            else if lock != nil && cents > 0 && over > 2.05 { kind = .stop }
            else if abs(cents) > (lock == nil ? 100 : 500) { kind = .ask }
        }
        return Reading(kind: kind, string: i, target: notes[i], cents: cents)
    }
}
