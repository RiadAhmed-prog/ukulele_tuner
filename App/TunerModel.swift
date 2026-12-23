import AVFoundation
import SwiftUI
import UIKit

struct Settings: Codable, Equatable {
    var mine: [Tuning] = []
    var selected = "p0"
    var size = UkeSize.concert
    var lowG = false
    var a4 = 440
    var tolerance = 3
    var buzz = true
    var filterNoise = true
    var leftHanded = false
    var flats = false
    var holdTone = false
}

struct Draft: Equatable {
    var id: String?
    var name: String
    var notes: [Int]
    var string = 0
}

final class TunerModel: ObservableObject {
    enum Tab: String, CaseIterable { case tune = "Tune", ear = "By ear", settings = "Settings" }
    enum MicState { case unknown, on, denied, failed }

    @Published var settings: Settings { didSet { if settings != oldValue { save() } } }
    @Published var tab = Tab.tune { didSet { if tab != oldValue { stopTone(); updateListening() } } }
    @Published var anyNote = false
    @Published var showsTunings = false { didSet { if showsTunings { blockMessage = nil } } }
    @Published var blockMessage: String?
    @Published var draft: Draft?
    @Published var pitch: Double?
    @Published var lock: Int?
    @Published var done = [false, false, false, false]
    @Published var playing: Int?
    @Published var mic = MicState.unknown

    private var guided = false
    private var otherString = false
    private var tracked: Double?          // last pitch we believe came from the locked string
    private var steadyFrames = 0
    private var silentFrames = 0
    private var smoother = PitchSmoother()
    private var isActive = false
    private let demo: String?
    private let listener = MicListener()
    private let player = TonePlayer()
    private var toneEnd: DispatchWorkItem?

    init() {
        let args = ProcessInfo.processInfo.arguments
        demo = args.firstIndex(of: "-demo").flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
        if demo == nil, let data = UserDefaults.standard.data(forKey: "settings"),
           let saved = try? JSONDecoder().decode(Settings.self, from: data) {
            settings = saved
        } else {
            settings = Settings()
        }
        listener.onFrame = { [weak self] hz in self?.hear(hz) }
        for name in [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                self?.audioChanged(note)
            }
        }
        if let demo { showDemo(demo) }
    }

    private func save() {
        guard demo == nil, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: "settings")
    }

    // MARK: What is showing

    var physics: StringPhysics { StringPhysics(size: settings.size, lowG: settings.lowG) }
    var homeID: String { settings.size == .baritone ? "p2" : settings.lowG ? "p1" : "p0" }
    var tunings: [Tuning] { settings.mine + Tuning.presets }
    var tuning: Tuning { tunings.first { $0.id == settings.selected } ?? tunings.first { $0.id == homeID } ?? Tuning.presets[0] }
    var names: [String] { settings.flats ? NoteName.flats : NoteName.sharps }
    var stringOrder: [Int] { settings.leftHanded ? [3, 2, 1, 0] : [0, 1, 2, 3] }
    func name(_ midi: Int) -> String { names[NoteName.pitchClass(midi)] }
    func hz(_ midi: Double) -> Double { Pitch.hz(midi, a4: Double(settings.a4)) }
    func hz(_ midi: Int) -> String { String(format: "%.0f", hz(Double(midi))) }

    var reading: Reading {
        Reading.evaluate(pitch: pitch, notes: tuning.notes, physics: physics, lock: lock,
                         tolerance: settings.tolerance, anyNote: anyNote, otherString: otherString)
    }

    var hint: String {
        let r = reading, note = name(r.target), far = abs(r.cents) > 50
        if mic == .denied { return "Microphone is off" }
        if mic == .failed { return "Can’t hear anything" }
        switch r.kind {
        case .idle: return "Listening…"
        case .ok: return anyNote ? "That’s \(note), in tune" : "In tune"
        case .stop: return "Stop. Loosen it now"
        case .ask: return lock == nil ? "Which string is this?" : "Is this the \(note) string?"
        case .low: return far ? "Much too low" : "Too low"
        case .high: return far ? "Much too high" : "Too high"
        }
    }

    var subHint: String {
        let r = reading, note = name(r.target)
        if mic == .denied { return "Tap here to turn it on in Settings" }
        if mic == .failed { return "Tap here to try again" }
        if anyNote { return "Highlighted notes belong to your tuning" }
        switch r.kind {
        case .idle: return lock == nil ? "Play any string" : "Play the \(note) string (string \(4 - r.string))"
        case .ok: return done.allSatisfy { $0 } ? "All four strings are ready. Go play!" : "Now play the next string"
        case .stop:
            let pull = StringPhysics.pull((pitch ?? 0) - Double(physics.base[r.string]))
            return "\(Int((pull * 100).rounded()))% of its normal pull. It could snap"
        case .ask: return lock == nil ? "Tap it below before you turn a peg" : "Check first, then \(r.cents < 0 ? "tighten" : "loosen") it slowly"
        case .low: return "Tighten the \(note) string" + (r.cents < -50 ? " slowly" : "")
        case .high: return "Loosen the \(note) string"
        }
    }

    // MARK: Listening

    func setActive(_ active: Bool) {
        isActive = active
        if !active { stopTone() }
        updateListening()
    }

    func updateListening() {
        guard demo == nil else { return }
        let wanted = isActive && tab == .tune
        UIApplication.shared.isIdleTimerDisabled = wanted
        guard wanted else {
            listener.stop()
            clearPitch()
            return
        }
        AVAudioApplication.requestRecordPermission { [weak self] allowed in
            DispatchQueue.main.async {
                guard let self, self.isActive, self.tab == .tune else { return }
                guard allowed else { self.mic = .denied; return }
                self.listener.filtersNoise = self.settings.filterNoise
                do { try self.listener.start(); self.mic = .on } catch { self.mic = .failed }
            }
        }
    }

    func fixMicrophone() {
        if mic == .denied, let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        else if mic == .failed { updateListening() }
    }

    private func audioChanged(_ note: Notification) {
        guard demo == nil else { return }
        if note.name == AVAudioSession.interruptionNotification {
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            stopTone()
            listener.stop()
            if AVAudioSession.InterruptionType(rawValue: raw) == .ended { updateListening() }
        } else if listener.isRunning {
            // Headphones were plugged in or out, so the microphone may have changed.
            listener.stop()
            updateListening()
        }
    }

    private func clearPitch() {
        pitch = nil
        otherString = false
        steadyFrames = 0
        silentFrames = 0
        smoother.reset()
    }

    func hear(_ hz: Double?) {
        guard let hz else {
            silentFrames += 1
            steadyFrames = 0
            if silentFrames == 6 { smoother.reset() }
            if silentFrames == 19 && moveOn() { clearPitch() }
            if silentFrames == 70 && pitch != nil { clearPitch() }
            return
        }
        silentFrames = 0
        guard let p = smoother.add(Pitch.midi(hz, a4: Double(settings.a4))) else { return }
        if let last = pitch, abs(p - last) > 1.5 { _ = moveOn() }

        // A jump that lands on another string's note is most likely that other string.
        let notes = tuning.notes
        if let lock {
            let jumped = tracked.map { abs(p - $0) > 2.5 } ?? true
            let nearLocked = abs(p - Double(notes[lock])) < 1
            otherString = jumped && !nearLocked && notes.indices.contains { $0 != lock && abs(p - Double(notes[$0])) < 1 }
            if !otherString { tracked = p }
        } else {
            otherString = false
        }
        pitch = p

        guard !anyNote else { return }
        let r = reading
        steadyFrames = r.kind == .ok ? steadyFrames + 1 : 0
        if steadyFrames == 6 {
            if !done[r.string] && settings.buzz { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            done[r.string] = true
        } else if done[r.string] && (r.kind == .low || r.kind == .high || r.kind == .stop) && abs(r.cents) > settings.tolerance + 2 {
            done[r.string] = false
        }
    }

    /// While stepping through a new tuning, goes to the next string once this one is in tune.
    private func moveOn() -> Bool {
        guard guided, let current = lock, done[current] else { return false }
        lock = done.firstIndex(of: false)
        guided = lock != nil
        tracked = nil
        otherString = false
        return true
    }

    func toggleLock(_ i: Int) {
        lock = lock == i ? nil : i
        guided = false
        tracked = nil
        otherString = false
        steadyFrames = 0
    }

    // MARK: Tunings

    func pick(_ t: Tuning) {
        switch physics.judge(t.notes).problem {
        case .tooHigh: blockMessage = "\(t.name) would pull a string too hard. Fit the right strings, then update My ukulele in Settings."
        case .wrongStrings: blockMessage = "\(t.name) is too low for the strings you have on. Fit the right strings, then update My ukulele in Settings."
        case nil:
            use(t.id, stepByStep: true)
            showsTunings = false
        }
    }

    private func use(_ id: String, stepByStep: Bool) {
        settings.selected = id
        done = [false, false, false, false]
        lock = stepByStep ? 0 : nil
        guided = stepByStep
        tracked = nil
        clearPitch()
    }

    func addTuning() {
        draft = Draft(id: nil, name: "My tuning", notes: physics.base)
        showsTunings = false
    }

    func edit(_ t: Tuning) {
        let ph = physics
        let safe = t.notes.indices.map { ph.zone(note: t.notes[$0], string: $0) == .stop ? ph.best(string: $0, pitchClass: t.notes[$0]) : t.notes[$0] }
        draft = Draft(id: t.isMine ? t.id : nil, name: t.isMine ? t.name : t.name + " copy", notes: safe)
        showsTunings = false
    }

    func cancelDraft() { draft = nil; showsTunings = true }

    func saveDraft() {
        guard let d = draft else { return }
        let trimmed = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let t = Tuning(id: d.id ?? "m" + UUID().uuidString, name: trimmed.isEmpty ? "My tuning" : trimmed, notes: d.notes)
        if let i = settings.mine.firstIndex(where: { $0.id == t.id }) { settings.mine[i] = t } else { settings.mine.append(t) }
        draft = nil
        if physics.judge(t.notes).problem == nil {
            use(t.id, stepByStep: true)
            tab = .tune
            anyNote = false
        } else {
            if settings.selected == t.id { use(homeID, stepByStep: false) }
            showsTunings = true
        }
    }

    func deleteDraft() {
        guard let id = draft?.id else { return }
        settings.mine.removeAll { $0.id == id }
        if settings.selected == id { use(homeID, stepByStep: false) }
        draft = nil
        showsTunings = true
    }

    /// Different strings are on, so go back to the tuning they are made for.
    func refit(size: UkeSize? = nil, lowG: Bool? = nil) {
        let before = physics.base
        if let size { settings.size = size }
        if let lowG { settings.lowG = lowG }
        if physics.base != before || physics.judge(tuning.notes).problem != nil { use(homeID, stepByStep: false) }
    }

    // MARK: By ear

    func tapTone(_ i: Int) {
        if playing == i { stopTone(); return }
        stopTone()
        do { try player.play(hz: hz(Double(tuning.notes[i])), hold: settings.holdTone) } catch { return }
        playing = i
        guard !settings.holdTone else { return }
        let end = DispatchWorkItem { [weak self] in self?.stopTone() }
        toneEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: end)
    }

    func stopTone() {
        toneEnd?.cancel()
        toneEnd = nil
        guard playing != nil else { return }
        player.stop()
        playing = nil
    }

    // MARK: Fixed states for checking screens against the design

    private func showDemo(_ s: String) {
        let sample = Tuning(id: "m1", name: "C minor 6", notes: [67, 60, 63, 69])
        mic = .on
        switch s {
        case "main": pitch = 66.68
        case "intune": pitch = 63.99; done = [true, true, true, false]
        case "any": anyNote = true; pitch = 66.18
        case "sheet": settings.mine = [sample]; pitch = 66.68; showsTunings = true
        case "editor": settings.mine = [sample]; draft = Draft(id: nil, name: "My tuning", notes: [67, 60, 64, 69], string: 2)
        case "stop": lock = 2; pitch = 66.8; done = [true, true, false, false]
        case "ear": tab = .ear; playing = 1
        case "settings": tab = .settings
        default: break
        }
    }
}
