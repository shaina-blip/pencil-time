import SwiftUI
import PencilTimeCore

/// Paper puzzle journal palette, taken from the prototype.
enum Theme {
    static let ink = Color(hex: 0x25163C)
    static let soft = Color(hex: 0x644B79)
    static let edge = Color(hex: 0xD9CBEA)
    static let plum = Color(hex: 0x59288B)
    static let deepPlum = Color(hex: 0x351457)
    static let paper = Color(hex: 0xFFFDFA)
    static let lilac = Color(hex: 0xEFE9FF)
    static let clockBox = Color(hex: 0xEEE2FB)
    static let pencil = Color(hex: 0xFCDF8C)
    static let shadow = Color(hex: 0xC9B6E0)
    static let chip = Color(hex: 0xFCF8FF)
    static let chipEdge = Color(hex: 0xAD93C7)

    static func title(_ style: Font.TextStyle) -> Font { .system(style, design: .serif).weight(.bold) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Lavender graph paper.
struct GraphPaper: View {
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 23
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
            var y: CGFloat = 0
            while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
            ctx.stroke(path, with: .color(Color(hex: 0x714DA7).opacity(0.07)), lineWidth: 1)
        }
        .background(Theme.lilac)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// White card with the prototype's chunky bottom shadow.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.edge))
            .background(Theme.shadow, in: RoundedRectangle(cornerRadius: 22, style: .continuous).offset(y: 4))
    }
}

/// The tilted yellow pencil sticker.
struct PencilSticker: View {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52
    var body: some View {
        Image(systemName: "pencil")
            .font(.system(size: size * 0.55, weight: .bold))
            .foregroundStyle(Theme.deepPlum)
            .frame(width: size, height: size)
            .background(Theme.pencil, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).stroke(Theme.deepPlum, lineWidth: 2))
            .background(Theme.deepPlum, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).offset(x: 3, y: 4))
            .rotationEffect(.degrees(-8))
            .accessibilityHidden(true)
    }
}

struct ScreenHeader: View {
    var eyebrow: String
    var title: String
    var body: some View {
        HStack(spacing: 16) {
            PencilSticker()
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow)
                    .font(.caption.weight(.heavy))
                    .tracking(1.5)
                    .foregroundStyle(Theme.soft)
                Text(title)
                    .font(Theme.title(.largeTitle))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 12)
            .background(Theme.plum.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
    }
}

struct OutlineButtonStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.bold))
            .foregroundStyle(selected ? .white : Color(hex: 0x432267))
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 10)
            .background(selected ? Theme.plum : Theme.chip.opacity(configuration.isPressed ? 0.6 : 1),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(selected ? Theme.plum : Theme.chipEdge))
            .contentShape(Rectangle())
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .underline()
            .foregroundStyle(Theme.soft.opacity(configuration.isPressed ? 0.6 : 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

extension Difficulty {
    var accessibilityName: String { "\(rawValue) out of 5, \(label)" }
}
