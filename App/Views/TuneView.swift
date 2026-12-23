import SwiftUI

struct TuneView: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Button { model.showsTunings = true } label: {
                HStack(spacing: 10 * k) {
                    Text(model.tuning.name).style(17 * k, .heavy)
                    Text(model.tuning.notes.map(model.name).joined(separator: " ")).style(17 * k, .bold).foregroundStyle(Color.muted)
                    Image(systemName: "chevron.down").font(.system(size: 13 * k, weight: .heavy))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 20 * k)
                .frame(height: 48 * k)
                .card(.white, 24 * k)
            }
            .buttonStyle(Press())
            .accessibilityHint("Choose another tuning")

            ModePicker(k: k, size: 16, height: 44).padding(.top, 14 * k)
            DialView(k: k).padding(.top, 18 * k)
            HintView(k: k, size: 24, small: 15).padding(.top, 16 * k)

            if model.anyNote {
                FineBar(k: k).padding(.top, 18 * k)
            } else {
                HStack(spacing: 10 * k) {
                    ForEach(model.stringOrder, id: \.self) { StringButton(i: $0, k: k) }
                }
                .padding(.top, 18 * k)
            }
        }
        .padding(.horizontal, 20 * k)
    }
}

struct ModePicker: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let size: CGFloat
    let height: CGFloat

    var body: some View {
        HStack(spacing: 4 * k) {
            segment("My strings", on: !model.anyNote) { model.anyNote = false }
            segment("Any note", on: model.anyNote) { model.anyNote = true }
        }
        .padding(4 * k)
        .card(.quiet, 16 * k)
    }

    private func segment(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).style(size * k, .heavy)
                .frame(maxWidth: .infinity)
                .frame(height: height * k)
                .card(on ? .white : .clear, 12 * k)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct HintView: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let size: CGFloat
    let small: CGFloat

    var body: some View {
        let words = VStack(spacing: 0) {
            Text(model.hint).style(size * k, .black).foregroundStyle(model.reading.kind == .stop ? Color.danger : Color.ink)
                .frame(height: size * 1.33 * k)
            Text(model.subHint).style(small * k, .semibold).foregroundStyle(Color.muted)
                .frame(height: small * 1.47 * k)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(height: 58 * k * size / 24, alignment: .top)
        if model.mic == .denied || model.mic == .failed {
            Button { model.fixMicrophone() } label: { words }.buttonStyle(Press())
        } else {
            words
        }
    }
}

struct StringButton: View {
    @EnvironmentObject var model: TunerModel
    let i: Int
    let k: CGFloat
    var wide = false

    var body: some View {
        let note = model.tuning.notes[i], r = model.reading
        let locked = model.lock == i, done = model.done[i]
        let active = model.pitch != nil && !model.anyNote && r.string == i && r.kind != .ask
        let status = done ? "✓ In tune" : locked ? "This one" : active ? "Hearing" : "Not yet"
        let fill: Color = done ? .mint : active ? .mangoSoft : .white
        Button { model.toggleLock(i) } label: {
            Group {
                if wide {
                    HStack(spacing: 0) {
                        Text(model.name(note)).style(48 * k, .black).frame(width: 84 * k, alignment: .leading)
                        Text("\(model.hz(note)) Hz").style(20 * k, .bold)
                        Spacer(minLength: 0)
                        Text(status).style(20 * k, .heavy)
                    }
                    .padding(.horizontal, 28 * k)
                    .frame(height: 100 * k)
                } else {
                    VStack(spacing: 2 * k) {
                        Text(model.name(note)).style(28 * k, .black).frame(height: 32 * k)
                        Text("\(model.hz(note)) Hz").style(13 * k, .bold).frame(height: 18 * k)
                        Text(status).style(13 * k, .heavy).frame(height: 18 * k)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 92 * k)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .card(fill, (wide ? 24 : 20) * k)
            .overlay {
                if locked { RoundedRectangle(cornerRadius: (wide ? 24 : 20) * k, style: .continuous).strokeBorder(Color.deep, lineWidth: 3 * k) }
            }
        }
        .buttonStyle(Press())
        .accessibilityLabel("String \(4 - i), \(model.name(note)), \(status)")
        .accessibilityHint(locked ? "Listen for any string" : "Listen for this string only")
    }
}

struct FineBar: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat

    var body: some View {
        let r = model.reading
        VStack(spacing: 0) {
            GeometryReader { g in
                ZStack {
                    Capsule().fill(Color.quiet).frame(height: 6 * k)
                    Capsule().fill(Color.deep).frame(width: 4 * k, height: 26 * k)
                    if model.pitch != nil {
                        Circle().fill(r.kind == .ok ? Color.switchOn : Color.mango)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3 * k))
                            .frame(width: 26 * k, height: 26 * k)
                            .offset(x: g.size.width * CGFloat(r.cents) / 100)
                    }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .frame(height: 34 * k)
            HStack {
                Text("Low").style(14 * k, .bold).foregroundStyle(Color.muted)
                Spacer()
                Text("Fine tuning").style(14 * k, .bold)
                Spacer()
                Text("High").style(14 * k, .bold).foregroundStyle(Color.muted)
            }
            .frame(height: 22 * k)
        }
        .padding(.horizontal, 22 * k)
        .frame(height: 92 * k)
        .card(.white, 20 * k)
        .accessibilityHidden(true)
    }
}
