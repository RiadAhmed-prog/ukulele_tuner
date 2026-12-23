import SwiftUI

/// The wide iPad layout, drawn at 1180 x 820.
struct PadLayout: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let top: CGFloat

    var body: some View {
        VStack(spacing: 24 * k) {
            HStack {
                HStack(spacing: 8 * k) { TabButtons(k: k, size: 18, height: 56, fills: false) }
                Spacer()
                if model.tab == .tune { ModePicker(k: k, size: 18, height: 48).frame(width: 332 * k) }
            }
            switch model.tab {
            case .tune: tune
            case .ear: EarView(k: k * 1.15).frame(width: 520 * k).frame(maxHeight: .infinity, alignment: .top)
            case .settings: SettingsView(k: k * 1.15).frame(width: 520 * k).frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(EdgeInsets(top: max(44 * k, top + 8), leading: 48 * k, bottom: 32 * k, trailing: 48 * k))
        .frame(width: 1180 * k)
    }

    private var tune: some View {
        HStack(spacing: 56 * k) {
            VStack(spacing: 20 * k) {
                DialView(k: k * 530 / 330)
                HintView(k: k, size: 34, small: 20)
            }
            .frame(width: 560 * k)
            VStack(spacing: 14 * k) {
                Button { model.showsTunings = true } label: {
                    HStack {
                        Text(model.tuning.name).style(20 * k, .heavy)
                        Spacer()
                        Text("Change tuning").style(20 * k, .heavy)
                    }
                    .lineLimit(1)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 28 * k)
                    .frame(height: 72 * k)
                    .card(.deep, 24 * k)
                }
                .buttonStyle(Press())
                if model.anyNote {
                    FineBar(k: k * 1.3)
                } else {
                    ForEach(model.stringOrder, id: \.self) { StringButton(i: $0, k: k, wide: true) }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity)
    }
}
