import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10 * k) {
                Text("Settings").style(32 * k, .black).frame(height: 40 * k)
                ukulele
                pitch
                strictness
                VStack(spacing: 0) {
                    SwitchRow(label: "Buzz when a string is in tune", isOn: $model.settings.buzz, k: k).frame(height: 50 * k)
                    SwitchRow(label: "Ignore background noise", isOn: $model.settings.filterNoise, k: k).frame(height: 50 * k)
                    SwitchRow(label: "Left-handed string order", isOn: $model.settings.leftHanded, k: k).frame(height: 50 * k)
                    SwitchRow(label: "Show flats (B♭) not sharps (A♯)", isOn: $model.settings.flats, k: k).frame(height: 50 * k)
                }
                .padding(.horizontal, 20 * k)
                .padding(.vertical, 4 * k)
                .card(.white, 20 * k)
            }
            .padding(.horizontal, 20 * k)
            .padding(.top, 4 * k)
            .padding(.bottom, 8 * k)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var ukulele: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("My ukulele").style(17 * k, .heavy).frame(height: 24 * k)
            Text("Used to work out what each string can take").style(14 * k, .semibold).foregroundStyle(Color.muted).frame(height: 20 * k)
            HStack(spacing: 6 * k) {
                ForEach(UkeSize.allCases, id: \.self) { size in
                    Chip(label: size.rawValue, isOn: model.settings.size == size, k: k) { model.refit(size: size) }
                }
            }
            .padding(.top, 8 * k)
            if model.settings.size != .baritone {
                HStack(spacing: 6 * k) {
                    Chip(label: "High G string", isOn: !model.settings.lowG, k: k) { model.refit(lowG: false) }
                    Chip(label: "Low G string", isOn: model.settings.lowG, k: k) { model.refit(lowG: true) }
                }
                .padding(.top, 6 * k)
            }
        }
        .padding(EdgeInsets(top: 12 * k, leading: 16 * k, bottom: 14 * k, trailing: 16 * k))
        .card(.white, 20 * k)
    }

    private var pitch: some View {
        HStack(spacing: 8 * k) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Reference pitch").style(17 * k, .heavy).frame(height: 24 * k)
                Text("440 is the usual one").style(14 * k, .semibold).foregroundStyle(Color.muted).frame(height: 20 * k)
            }
            Spacer(minLength: 0)
            step("minus", "Lower reference pitch") { model.settings.a4 = max(415, model.settings.a4 - 1) }
            Text(verbatim: "\(model.settings.a4)").style(19 * k, .black).monospacedDigit().frame(width: 44 * k)
            step("plus", "Raise reference pitch") { model.settings.a4 = min(466, model.settings.a4 + 1) }
        }
        .padding(.horizontal, 20 * k)
        .padding(.vertical, 10 * k)
        .card(.white, 20 * k)
    }

    private func step(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16 * k, weight: .heavy))
                .frame(width: 44 * k, height: 44 * k)
                .card(.quiet, 14 * k)
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
    }

    private var strictness: some View {
        VStack(alignment: .leading, spacing: 8 * k) {
            Text("How strict is “in tune”?").style(17 * k, .heavy).frame(height: 24 * k)
            HStack(spacing: 8 * k) {
                Chip(label: "Relaxed", isOn: model.settings.tolerance == 5, k: k, size: 16, height: 48, note: "±5 cents") { setTolerance(5) }
                Chip(label: "Normal", isOn: model.settings.tolerance == 3, k: k, size: 16, height: 48, note: "±3 cents") { setTolerance(3) }
                Chip(label: "Exact", isOn: model.settings.tolerance == 1, k: k, size: 16, height: 48, note: "±1 cent") { setTolerance(1) }
            }
        }
        .padding(EdgeInsets(top: 12 * k, leading: 20 * k, bottom: 14 * k, trailing: 20 * k))
        .card(.white, 20 * k)
    }

    private func setTolerance(_ value: Int) {
        model.settings.tolerance = value
        model.done = [false, false, false, false]
    }
}
