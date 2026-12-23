import SwiftUI

struct EarView: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    private let places = ["4th string (top)", "3rd string", "2nd string", "1st string (bottom)"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tune by ear").style(32 * k, .black).frame(height: 40 * k)
            Text("Tap a string to hear its note, then match it.").style(16 * k, .semibold).foregroundStyle(Color.muted)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(height: 24 * k)
                .padding(.top, 4 * k)
            VStack(spacing: 12 * k) {
                ForEach(model.stringOrder, id: \.self) { row($0) }
            }
            .padding(.top, 20 * k)
            SwitchRow(label: "Hold the note until I tap again",
                      isOn: Binding(get: { model.settings.holdTone }, set: { model.stopTone(); model.settings.holdTone = $0 }),
                      k: k, size: 17)
                .padding(.horizontal, 20 * k)
                .frame(height: 60 * k)
                .card(.white, 20 * k)
                .padding(.top, 20 * k)
        }
        .padding(.horizontal, 20 * k)
    }

    private func row(_ i: Int) -> some View {
        let note = model.tuning.notes[i], on = model.playing == i
        return Button { model.tapTone(i) } label: {
            HStack(spacing: 18 * k) {
                Text(model.name(note)).style(48 * k, .black).lineLimit(1).minimumScaleFactor(0.6).frame(width: 60 * k, alignment: .leading)
                VStack(alignment: .leading, spacing: 4 * k) {
                    Text(places[i]).style(15 * k, .bold)
                    Text("\(model.hz(note)) Hz").style(15 * k, .bold)
                }
                Spacer(minLength: 0)
                Text(on ? "Playing" : "Play").style(16 * k, .heavy)
            }
            .padding(.horizontal, 24 * k)
            .frame(height: 96 * k)
            .card(on ? .mangoSoft : .white, 24 * k)
        }
        .buttonStyle(Press())
    }
}
