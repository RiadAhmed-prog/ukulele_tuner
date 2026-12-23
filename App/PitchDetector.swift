import Accelerate
import Foundation

/// Finds the pitch of a plucked string by comparing the sound with a delayed copy of itself
/// (the McLeod pitch method). The delay that matches best is one full vibration.
final class PitchDetector {
    static let windowSize = 4096
    let sampleRate: Double
    private let minLag: Int, maxLag: Int
    private var match: [Double]

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        minLag = Int(sampleRate / 1100)
        maxLag = min(Int(sampleRate / 62), Self.windowSize / 2)
        match = [Double](repeating: 0, count: maxLag + 3)
    }

    /// Returns the frequency in Hz, or nil when there is no clear note.
    func detect(_ input: [Float], minLevel: Float, minClarity: Double) -> Double? {
        let n = Self.windowSize
        guard input.count >= n else { return nil }
        var x = Array(input.suffix(n))
        var mean: Float = 0
        vDSP_meanv(x, 1, &mean, vDSP_Length(n))
        var shift = -mean
        vDSP_vsadd(x, 1, &shift, &x, 1, vDSP_Length(n))
        var energy: Float = 0
        vDSP_svesq(x, 1, &energy, vDSP_Length(n))
        guard sqrt(energy / Float(n)) >= minLevel else { return nil }

        var m = 2 * Double(energy)
        x.withUnsafeBufferPointer { buffer in
            guard let p = buffer.baseAddress else { return }
            for t in 0...(maxLag + 1) {
                var r: Float = 0
                vDSP_dotpr(p, 1, p + t, 1, &r, vDSP_Length(n - t))
                if t > 0 {
                    let a = Double(p[t - 1]), b = Double(p[n - t])
                    m -= a * a + b * b
                }
                match[t] = m > 0 ? 2 * Double(r) / m : 0
            }
        }

        // The highest point of every hump after the first dip.
        var t = 1
        while t < maxLag && match[t] > 0 { t += 1 }
        var peaks: [Int] = []
        while t < maxLag {
            while t < maxLag && match[t] <= 0 { t += 1 }
            var top = -1
            while t < maxLag && match[t] > 0 {
                if match[t] > match[t - 1] && match[t] >= match[t + 1] && (top < 0 || match[t] > match[top]) { top = t }
                t += 1
            }
            if top >= minLag { peaks.append(top) }
        }
        guard let best = peaks.map({ match[$0] }).max(), best >= minClarity,
              let first = peaks.first(where: { match[$0] >= 0.9 * best }) else { return nil }

        // Measuring over several vibrations gives a much finer answer than measuring one.
        var period = refine(first)
        var k = 2
        while Double(k) * period < Double(maxLag - 2) {
            let guess = Int((Double(k) * period).rounded())
            var top = guess
            for j in (guess - 2)...(guess + 2) where match[j] > match[top] { top = j }
            if abs(top - guess) == 2 || match[top] < 0.8 * match[first] { break }
            period = refine(top) / Double(k)
            k += 1
        }
        return sampleRate / period
    }

    private func refine(_ i: Int) -> Double {
        let a = match[i - 1], b = match[i], c = match[i + 1], d = a - 2 * b + c
        return d == 0 ? Double(i) : Double(i) + 0.5 * (a - c) / d
    }
}

/// Steadies the readings: takes the middle of the last few, but follows real jumps at once.
struct PitchSmoother {
    private var recent: [Double] = []
    private var strays: [Double] = []

    mutating func reset() { recent = []; strays = [] }

    mutating func add(_ midi: Double) -> Double? {
        if let middle = median(recent), abs(midi - middle) > 0.8 {
            strays.append(midi)
            if strays.count < 2 { return nil }
            recent = strays
            strays = []
        } else {
            strays = []
            recent.append(midi)
            if recent.count > 5 { recent.removeFirst() }
        }
        return median(recent)
    }

    private func median(_ v: [Double]) -> Double? {
        guard !v.isEmpty else { return nil }
        let s = v.sorted(), h = s.count / 2
        return s.count % 2 == 1 ? s[h] : (s[h - 1] + s[h]) / 2
    }
}
