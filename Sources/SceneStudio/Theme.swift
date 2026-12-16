import SwiftUI

extension Color {
    private static func gray(_ value: Int) -> Color {
        let level = Double(value) / 255
        return Color(.sRGB, red: level, green: level, blue: level)
    }

    private static func adaptive(_ light: Color, _ dark: Color) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let darkMode = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(darkMode ? dark : light)
        })
    }

    static let canvas = adaptive(.white, gray(0x0A))
    static let surface = adaptive(.white, gray(0x17))
    static let ink = adaptive(gray(0x0A), gray(0xFA))
    static let secondaryInk = adaptive(gray(0x73), gray(0xA3))
    static let outline = adaptive(gray(0xE5), .white.opacity(0.10))
    static let soft = adaptive(gray(0xF5), gray(0x26))
    static let action = adaptive(gray(0x17), gray(0xE5))
    static let onAction = adaptive(.white, .black)
    static let danger = Color(.sRGB, red: 231 / 255, green: 0, blue: 11 / 255)
}

extension View {
    func surfaceBox(fill: Color = .surface, stroke: Color = .outline, shadow: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return background(shape.fill(fill)
            .shadow(color: .black.opacity(shadow ? 0.05 : 0), radius: 2, y: 1))
            .overlay(shape.strokeBorder(stroke, lineWidth: 1).allowsHitTesting(false))
    }
}

struct StudioButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(primary ? Color.onAction : Color.ink)
            .frame(height: 36)
            .surfaceBox(fill: primary ? .action : (hovering ? .soft : .surface),
                        stroke: primary ? .clear : .outline)
            .contentShape(Rectangle())
            .opacity(!enabled ? 0.55 : configuration.isPressed ? 0.72 : hovering && primary ? 0.89 : 1)
            .onHover { hovering = $0 }
    }
}

struct FieldGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).fontWeight(.medium).frame(height: 20)
            content()
        }
    }
}
