import SwiftUI

/// The clock dial. Drawn on a 330-point face and scaled by k.
struct DialView: View {
    @EnvironmentObject var model: TunerModel
    @Environment(\.accessibilityReduceMotion) private var stillness
    let k: CGFloat

    var body: some View {
        let r = model.reading
        let ok = r.kind == .ok, stop = r.kind == .stop
        let face: Color = ok ? .mint : stop ? .danger : .deep
        let marks: Color = ok ? .ink : .white
        let hand: Color = ok ? .deep : stop ? .white : .mango
        ZStack {
            Circle().fill(face)
            Canvas { context, size in
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: k, y: k)
                if model.anyNote { drawClock(&context, reading: r, marks: marks) }
                else { drawScale(&context, marks: marks, zone: ok ? .mintLight : stop ? Color(hex: 0xD9736B) : .zone) }
            }
            if let p = model.pitch {
                let degrees = model.anyNote ? p * 30 : Double(min(50, max(-50, r.cents))) * 2.6
                let length: CGFloat = model.anyNote ? 60 : 100
                let middle: CGFloat = model.anyNote ? 90 : 68
                RoundedRectangle(cornerRadius: 5 * k).fill(hand)
                    .frame(width: 10 * k, height: length * k)
                    .offset(y: (middle - 165) * k)
                    .rotationEffect(.degrees(degrees))
                    .animation(stillness ? nil : .easeOut(duration: 0.28), value: degrees)
                    .id(model.anyNote)
            }
            hub(r, ok: ok)
        }
        .frame(width: 330 * k, height: 330 * k)
        .animation(stillness ? nil : .easeOut(duration: 0.25), value: r.kind)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.pitch == nil ? "Dial. No note heard" : "\(model.name(r.target)), \(centsText(r))")
    }

    private func hub(_ r: Reading, ok: Bool) -> some View {
        let unsure = r.kind == .ask || r.kind == .stop
        let shown = unsure ? Int((model.pitch ?? 0).rounded()) : r.target
        return ZStack {
            Circle().fill(ok ? Color.deep : Color.paper)
            if let p = model.pitch {
                VStack(spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 0) {
                        Text(model.name(shown)).style(88 * k, .black)
                        Text("\(NoteName.octave(shown))").style(26 * k, .heavy)
                    }
                    .frame(height: 84 * k)
                    Text(String(format: "%.1f Hz", model.hz(p))).style(18 * k, .heavy).monospacedDigit()
                        .frame(height: 24 * k)
                    Text(unsure ? "aiming for \(model.hz(r.target)) Hz" : centsText(r)).style(14 * k, .bold).monospacedDigit()
                        .frame(height: 20 * k)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 10 * k)
            } else {
                Text("Play\na string").style(22 * k, .heavy).multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(ok ? Color.white : Color.ink)
        .frame(width: 176 * k, height: 176 * k)
    }

    private func centsText(_ r: Reading) -> String {
        if r.cents == 0 { return "Spot on" }
        let n = abs(r.cents)
        return "\(n) \(n == 1 ? "cent" : "cents") \(r.cents < 0 ? "low" : "high")"
    }

    private func point(_ degrees: Double, _ radius: Double) -> CGPoint {
        let a = (degrees - 90) * .pi / 180
        return CGPoint(x: cos(a) * radius, y: sin(a) * radius)
    }

    private func tick(_ c: inout GraphicsContext, _ degrees: Double, _ from: Double, _ to: Double, _ width: CGFloat, _ color: Color) {
        var path = Path()
        path.move(to: point(degrees, from))
        path.addLine(to: point(degrees, to))
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    private func drawScale(_ c: inout GraphicsContext, marks: Color, zone: Color) {
        let half = Double(model.settings.tolerance) * 2.6 + 1.5
        var arc = Path()
        arc.addArc(center: .zero, radius: 142, startAngle: .degrees(-90 - half), endAngle: .degrees(-90 + half), clockwise: false)
        c.stroke(arc, with: .color(zone), style: StrokeStyle(lineWidth: 16))
        for cents in stride(from: -50, through: 50, by: 5) {
            let big = cents % 25 == 0
            tick(&c, Double(cents) * 2.6, big ? 126 : 136, 148, big ? 4 : 2.5, marks.opacity(big ? 1 : 0.65))
        }
        c.draw(Text("Low").style(15, .heavy).foregroundColor(marks), at: CGPoint(x: -58, y: 129))
        c.draw(Text("High").style(15, .heavy).foregroundColor(marks), at: CGPoint(x: 58, y: 129))
    }

    private func drawClock(_ c: inout GraphicsContext, reading r: Reading, marks: Color) {
        for i in 0..<60 {
            let big = i % 5 == 0
            tick(&c, Double(i) * 6, 153, 159, big ? 3 : 1.5, marks.opacity(big ? 1 : 0.5))
        }
        let ok = r.kind == .ok
        let heard = model.pitch == nil ? -1 : NoteName.pitchClass(r.target)
        let mine = Set(model.tuning.notes.map(NoteName.pitchClass))
        for (i, label) in model.names.enumerated() {
            let at = point(Double(i) * 30, 126)
            var fill: Color?
            var text: Color = marks
            if i == heard { fill = ok ? .deep : .mango; text = ok ? .white : .ink }
            else if mine.contains(i) { fill = ok ? .mintLight : Color(hex: 0x2C5F58) }
            if let fill { c.fill(Path(ellipseIn: CGRect(x: at.x - 19, y: at.y - 19, width: 38, height: 38)), with: .color(fill)) }
            c.draw(Text(label).style(19, .heavy).foregroundColor(text), at: at)
        }
    }
}
