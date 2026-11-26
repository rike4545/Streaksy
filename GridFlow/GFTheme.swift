import SwiftUI

enum GFVisualTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case gridflow
    case sunrise
    case celestial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gridflow: return "GridFlow"
        case .sunrise: return "Sunrise"
        case .celestial: return "Celestial"
        }
    }

    var subtitle: String {
        switch self {
        case .gridflow: return "Cool gradient with soft glows"
        case .sunrise: return "Warm ambient sky tones"
        case .celestial: return "Astronomy-inspired night horizon"
        }
    }
}

struct GFThemeStar: Hashable {
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat
    let opacity: Double
}

enum GFTheme {
    static let cardCornerRadius: CGFloat = 18
    static let cardPadding: CGFloat = 12
    static let sectionSpacing: CGFloat = 14
    static let heroCornerRadius: CGFloat = 22

    static let celestialStars: [GFThemeStar] = [
        .init(x: 0.08, y: 0.16, size: 3, opacity: 0.92),
        .init(x: 0.17, y: 0.20, size: 2, opacity: 0.65),
        .init(x: 0.29, y: 0.18, size: 4, opacity: 0.95),
        .init(x: 0.37, y: 0.24, size: 2, opacity: 0.66),
        .init(x: 0.49, y: 0.15, size: 5, opacity: 0.96),
        .init(x: 0.58, y: 0.22, size: 3, opacity: 0.75),
        .init(x: 0.70, y: 0.17, size: 4, opacity: 0.88),
        .init(x: 0.81, y: 0.23, size: 3, opacity: 0.72),
        .init(x: 0.90, y: 0.16, size: 4, opacity: 0.93),
        .init(x: 0.12, y: 0.33, size: 2, opacity: 0.50),
        .init(x: 0.41, y: 0.31, size: 2, opacity: 0.54),
        .init(x: 0.77, y: 0.30, size: 2, opacity: 0.48)
    ]

    static func backgroundGradient(for scheme: ColorScheme, theme: GFVisualTheme) -> LinearGradient {
        switch theme {
        case .gridflow:
            let top = scheme == .dark ? Color(red: 0.08, green: 0.10, blue: 0.13) : Color(red: 0.95, green: 0.97, blue: 1.0)
            let bottom = scheme == .dark ? Color(red: 0.04, green: 0.05, blue: 0.07) : Color(red: 0.98, green: 0.96, blue: 0.93)
            return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)

        case .sunrise:
            let top = scheme == .dark ? Color(red: 0.22, green: 0.16, blue: 0.20) : Color(red: 1.0, green: 0.92, blue: 0.84)
            let middle = scheme == .dark ? Color(red: 0.16, green: 0.11, blue: 0.18) : Color(red: 0.98, green: 0.84, blue: 0.72)
            let bottom = scheme == .dark ? Color(red: 0.09, green: 0.08, blue: 0.14) : Color(red: 0.95, green: 0.78, blue: 0.66)
            return LinearGradient(colors: [top, middle, bottom], startPoint: .top, endPoint: .bottom)

        case .celestial:
            let top = scheme == .dark ? Color(red: 0.03, green: 0.06, blue: 0.15) : Color(red: 0.18, green: 0.26, blue: 0.44)
            let middle = scheme == .dark ? Color(red: 0.08, green: 0.08, blue: 0.18) : Color(red: 0.34, green: 0.39, blue: 0.58)
            let bottom = scheme == .dark ? Color(red: 0.17, green: 0.10, blue: 0.15) : Color(red: 0.60, green: 0.53, blue: 0.55)
            return LinearGradient(colors: [top, middle, bottom], startPoint: .top, endPoint: .bottom)
        }
    }

    static func glowColor(for scheme: ColorScheme, theme: GFVisualTheme) -> Color {
        switch theme {
        case .gridflow:
            return Color(red: 0.35, green: 0.55, blue: 0.95)
        case .sunrise:
            return scheme == .dark
                ? Color(red: 0.97, green: 0.57, blue: 0.33)
                : Color(red: 1.0, green: 0.70, blue: 0.36)
        case .celestial:
            return scheme == .dark
                ? Color(red: 0.78, green: 0.84, blue: 1.0)
                : Color(red: 0.62, green: 0.70, blue: 0.95)
        }
    }
}

struct GFBackground: View {
    @Environment(\.colorScheme) private var scheme
    @AppStorage("gfVisualTheme") private var visualThemeRaw: String = GFVisualTheme.gridflow.rawValue

    private var visualTheme: GFVisualTheme {
        GFVisualTheme(rawValue: visualThemeRaw) ?? .gridflow
    }

    var body: some View {
        ZStack {
            GFTheme.backgroundGradient(for: scheme, theme: visualTheme)

            switch visualTheme {
            case .gridflow:
                Circle()
                    .fill(GFTheme.glowColor(for: scheme, theme: visualTheme).opacity(scheme == .dark ? 0.25 : 0.18))
                    .frame(width: 420, height: 420)
                    .blur(radius: 30)
                    .offset(x: -140, y: -260)

                Circle()
                    .fill(Color.orange.opacity(scheme == .dark ? 0.10 : 0.12))
                    .frame(width: 320, height: 320)
                    .blur(radius: 30)
                    .offset(x: 160, y: 220)

            case .sunrise:
                Circle()
                    .fill(Color(red: 1.0, green: 0.58, blue: 0.38).opacity(scheme == .dark ? 0.26 : 0.24))
                    .frame(width: 420, height: 420)
                    .blur(radius: 38)
                    .offset(x: 130, y: 220)

                Circle()
                    .fill(Color(red: 0.98, green: 0.78, blue: 0.50).opacity(scheme == .dark ? 0.20 : 0.16))
                    .frame(width: 260, height: 260)
                    .blur(radius: 28)
                    .offset(x: -160, y: -220)

            case .celestial:
                GeometryReader { geo in
                    ForEach(Array(GFTheme.celestialStars.enumerated()), id: \.offset) { _, star in
                        Circle()
                            .fill(.white.opacity(star.opacity))
                            .frame(width: star.size, height: star.size)
                            .position(x: geo.size.width * star.x, y: geo.size.height * star.y)
                    }
                }
                .allowsHitTesting(false)

                Circle()
                    .fill(Color(red: 0.93, green: 0.84, blue: 0.62).opacity(scheme == .dark ? 0.26 : 0.18))
                    .frame(width: 260, height: 260)
                    .blur(radius: 42)
                    .offset(x: 30, y: -250)

                RoundedRectangle(cornerRadius: 120)
                    .fill(Color(red: 0.95, green: 0.54, blue: 0.31).opacity(scheme == .dark ? 0.18 : 0.12))
                    .frame(height: 220)
                    .blur(radius: 55)
                    .offset(y: 320)
            }
        }
        .ignoresSafeArea()
    }
}

struct GFCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .padding(GFTheme.cardPadding)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: GFTheme.cardCornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: GFTheme.cardCornerRadius)
                    .strokeBorder(.white.opacity(scheme == .dark ? 0.08 : 0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(scheme == .dark ? 0.25 : 0.08), radius: 12, y: 6)
    }
}

extension View {
    func gfCard() -> some View {
        modifier(GFCardModifier())
    }
}
