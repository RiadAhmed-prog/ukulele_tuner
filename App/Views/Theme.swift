import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    static let ink = Color(hex: 0x0F2E2A)
    static let deep = Color(hex: 0x0F3A36)
    static let paper = Color(hex: 0xF1F7F5)
    static let quiet = Color(hex: 0xDCE9E5)
    static let muted = Color(hex: 0x47645E)
    static let mint = Color(hex: 0x6BE3B4)
    static let mintSoft = Color(hex: 0xBFEFDC)
    static let mintLight = Color(hex: 0xA9F0D3)
    static let mango = Color(hex: 0xFFB224)
    static let mangoSoft = Color(hex: 0xFFD98C)
    static let zone = Color(hex: 0x2FA583)
    static let danger = Color(hex: 0xB3261E)
    static let switchOn = Color(hex: 0x0F7A64)
    static let switchOff = Color(hex: 0x7F9791)
}

extension Text {
    func style(_ size: CGFloat, _ weight: Font.Weight) -> Text {
        font(.system(size: size, weight: weight, design: .rounded))
    }
}

extension View {
    func card(_ color: Color, _ radius: CGFloat) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color))
    }
}

/// Shrinks a little when pressed. The whole shape can be tapped, not only its text.
struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Chip: View {
    let label: String
    let isOn: Bool
    let k: CGFloat
    var size: CGFloat = 14
    var height: CGFloat = 44
    var note: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(label).style(size * k, .heavy)
                if let note { Text(note).style(13 * k, .bold) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isOn ? Color.white : Color.ink)
            .frame(maxWidth: .infinity)
            .frame(height: height * k)
            .card(isOn ? .deep : .quiet, 12 * k)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct SwitchRow: View {
    let label: String
    @Binding var isOn: Bool
    let k: CGFloat
    var size: CGFloat = 16

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack {
                Text(label).style(size * k, .heavy).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8 * k)
                Capsule().fill(isOn ? Color.switchOn : Color.switchOff)
                    .frame(width: 52 * k, height: 32 * k)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle().fill(Color.white).frame(width: 26 * k, height: 26 * k).padding(3 * k)
                    }
            }
        }
        .buttonStyle(Press())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isOn.toggle() }
    }
}
