import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: TunerModel

    var body: some View {
        GeometryReader { g in
            let safe = g.safeAreaInsets
            let w = g.size.width + safe.leading + safe.trailing
            let h = g.size.height + safe.top + safe.bottom
            let wide = w > h && w >= 1000
            // The design is drawn at 390 x 844 (iPhone) and 1180 x 820 (iPad); k scales it to this screen.
            let k = min(w / 390, h / 844)
            ZStack {
                Color.paper
                if wide {
                    PadLayout(k: min(w / 1180, h / 820), top: safe.top)
                } else {
                    PhoneLayout(k: k, top: max(safe.top, 0))
                }
                if model.showsTunings {
                    TuningSheet(k: k, maxHeight: min(800 * k, h - safe.top - 8), floats: wide)
                        .transition(.opacity)
                }
                if model.draft != nil {
                    ZStack {
                        Color.paper
                        EditorView(k: k, top: safe.top).frame(width: 390 * k)
                    }
                }
            }
            .frame(width: w, height: h)
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .foregroundStyle(Color.ink)
        .animation(.easeOut(duration: 0.2), value: model.showsTunings)
    }
}

struct PhoneLayout: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let top: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch model.tab {
                case .tune: TuneView(k: k).padding(.top, max(56 * k, top + 2))
                case .ear: EarView(k: k).padding(.top, max(64 * k, top + 8))
                case .settings: SettingsView(k: k).padding(.top, max(48 * k, top))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            HStack(spacing: 8 * k) { TabButtons(k: k, size: 16, height: 52, fills: true) }
                .padding(EdgeInsets(top: 8 * k, leading: 20 * k, bottom: 28 * k, trailing: 20 * k))
        }
        .frame(width: 390 * k)
    }
}

struct TabButtons: View {
    @EnvironmentObject var model: TunerModel
    let k: CGFloat
    let size: CGFloat
    let height: CGFloat
    let fills: Bool

    var body: some View {
        ForEach(TunerModel.Tab.allCases, id: \.self) { tab in
            let on = model.tab == tab
            Button { model.tab = tab } label: {
                Text(tab.rawValue).style(size * k, .heavy)
                    .foregroundStyle(on ? Color.white : Color.ink)
                    .padding(.horizontal, fills ? 0 : 28 * k)
                    .frame(maxWidth: fills ? .infinity : nil)
                    .frame(height: height * k)
                    .card(on ? .deep : .clear, 18 * k)
            }
            .buttonStyle(Press())
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
