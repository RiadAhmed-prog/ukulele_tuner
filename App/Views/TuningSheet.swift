import SwiftUI

struct TuningSheet: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let maxHeight: CGFloat
    let floats: Bool

    var body: some View {
        ZStack(alignment: floats ? .center : .bottom) {
            Color(hex: 0x08201D).opacity(0.55)
                .onTapGesture { model.showsTunings = false }
                .accessibilityHidden(true)
            panel
                .frame(width: 390 * k)
                .frame(maxHeight: maxHeight)
                .fixedSize(horizontal: false, vertical: true)
                .background(shape.fill(Color.paper))
                .clipShape(shape)
        }
    }

    private var shape: UnevenRoundedRectangle {
        let r = 32 * k, low = floats ? r : 0
        return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: low, bottomTrailingRadius: low, topTrailingRadius: r, style: .continuous)
    }

    private var panel: some View {
        VStack(spacing: 10 * k) {
            HStack {
                Text("Choose a tuning").style(26 * k, .black)
                Spacer()
                Button { model.showsTunings = false } label: {
                    Text("Done").style(16 * k, .heavy).padding(.horizontal, 16 * k).frame(height: 44 * k).card(.quiet, 22 * k)
                }
                .buttonStyle(Press())
            }
            if let message = model.blockMessage {
                Text(message).style(15 * k, .bold).foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16 * k)
                    .padding(.vertical, 12 * k)
                    .card(.danger, 16 * k)
            }
            ScrollView {
                VStack(spacing: 8 * k) {
                    Button { model.addTuning() } label: {
                        Text("+ Add my own tuning").style(17 * k, .heavy).foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity).frame(height: 56 * k).card(.deep, 18 * k)
                    }
                    .buttonStyle(Press())
                    ForEach(model.tunings) { row($0) }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(listHeight, maxHeight - (model.blockMessage == nil ? 98 : 190) * k))
        }
        .padding(EdgeInsets(top: 20 * k, leading: 20 * k, bottom: 24 * k, trailing: 20 * k))
    }

    private var listHeight: CGFloat { (56 + 80 * CGFloat(model.tunings.count)) * k }

    private func row(_ t: Tuning) -> some View {
        let verdict = model.physics.judge(t.notes)
        let on = t.id == model.tuning.id
        let tone: Color = verdict.problem != nil ? .danger : verdict.isTight ? Color(hex: 0x8A4B00) : Color(hex: 0x0B6B56)
        return HStack(spacing: 0) {
            Button { model.pick(t) } label: {
                HStack(spacing: 8 * k) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(t.name).style(17 * k, .heavy).frame(height: 22 * k)
                        Text("\(model.hz(t.notes.min() ?? 0)) to \(model.hz(t.notes.max() ?? 0)) Hz").style(13 * k, .semibold).frame(height: 18 * k)
                        Text(verdict.text).style(13 * k, .heavy).foregroundStyle(tone).frame(height: 18 * k)
                    }
                    Spacer(minLength: 0)
                    Text(t.notes.map(model.name).joined(separator: " ")).style(17 * k, .black)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, 16 * k)
                .padding(.trailing, 8 * k)
                .frame(maxWidth: .infinity)
                .frame(height: 72 * k)
            }
            .buttonStyle(Press())
            .accessibilityAddTraits(on ? .isSelected : [])
            Button { model.edit(t) } label: {
                Text("Edit").style(15 * k, .heavy).underline().frame(width: 60 * k, height: 72 * k)
            }
            .buttonStyle(Press())
            .accessibilityLabel("Edit \(t.name)")
        }
        .card(on ? .mintSoft : .white, 18 * k)
    }
}
