import AVFoundation

/// Listens to the microphone and reports a frequency about 23 times a second. Nothing is stored.
final class MicListener {
    var onFrame: ((Double?) -> Void)?
    var filtersNoise = true

    private let engine = AVAudioEngine()
    private let queue = DispatchQueue(label: "pitch", qos: .userInteractive)
    private var samples: [Float] = []
    private var detector: PitchDetector?
    private(set) var isRunning = false

    func start() throws {
        guard !isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw NSError(domain: "UkeTuner", code: 1) }
        let detector = PitchDetector(sampleRate: format.sampleRate)
        self.detector = detector
        queue.sync { samples = [] }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData else { return }
            let chunk = Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
            self.queue.async { self.consume(chunk, detector) }
        }
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
    }

    private func consume(_ chunk: [Float], _ detector: PitchDetector) {
        samples.append(contentsOf: chunk)
        let window = PitchDetector.windowSize, hop = 2048
        while samples.count >= window {
            let quiet = filtersNoise
            let hz = detector.detect(Array(samples[0..<window]), minLevel: quiet ? 0.002 : 0.0008, minClarity: quiet ? 0.85 : 0.75)
            samples.removeFirst(hop)
            DispatchQueue.main.async { [weak self] in self?.onFrame?(hz) }
        }
    }
}

/// Plays a soft plucked note to tune against.
final class TonePlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func play(hz: Double, hold: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        guard let buffer = makeBuffer(hz: hz, hold: hold) else { return }
        if !engine.isRunning { try engine.start() }
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: hold ? .loops : [])
        player.play()
    }

    func stop() {
        player.stop()
        engine.stop()
    }

    private func makeBuffer(hz: Double, hold: Bool) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let rate = format.sampleRate
        // A held note loops, so its buffer must hold a whole number of vibrations.
        let cycles = (hz).rounded(.down)
        let count = hold ? Int((cycles * rate / hz).rounded()) : Int(rate * 2.2)
        let f = hold ? cycles * rate / Double(count) : hz
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        let parts: [(harmonic: Double, level: Double)] = [(1, 0.30), (2, 0.12), (3, 0.05), (4, 0.02)]
        for i in 0..<count {
            let t = Double(i) / rate
            var s = 0.0
            for part in parts {
                let fade = hold ? 1 : exp(-t * (1.2 + part.harmonic * 0.8))
                s += part.level * fade * sin(2 * .pi * f * part.harmonic * t)
            }
            if !hold { s *= min(1, t / 0.005) * min(1, (2.2 - t) / 0.1) }
            out[i] = Float(s)
        }
        return buffer
    }
}
