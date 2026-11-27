import SwiftUI

// MARK: - Buttons

/// Gentle press feedback used by every custom button.
struct PressableStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

enum BigButtonKind {
    case filled(Color)
    case tinted(Color)
    case outlined(Color)
}

/// Large two-line button label: title in the patient's language, small English hint under it.
struct BigButtonLabel: View {
    let title: String
    let hint: String
    let symbol: String
    var kind: BigButtonKind = .filled(Theme.brand)
    var showsChevron = true
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .frame(width: 50, height: 50)
                .background(iconBackground, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.bold())
                if app.language.needsEnglishHint { Text(hint).font(.footnote).opacity(0.8) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if showsChevron { Image(systemName: "chevron.right").font(.headline).opacity(0.6) }
        }
        .foregroundStyle(foreground)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 82)
        .background { RoundedRectangle(cornerRadius: 22, style: .continuous).fill(background) }
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(stroke, lineWidth: 1.5) }
        .shadow(color: shadow, radius: 14, y: 6)
        .accessibilityElement(children: .combine)
    }

    private var foreground: Color {
        switch kind {
        case .filled: .white
        case .tinted(let c), .outlined(let c): c
        }
    }

    private var background: AnyShapeStyle {
        switch kind {
        case .filled(let c): AnyShapeStyle(c.gradient)
        case .tinted(let c): AnyShapeStyle(c.opacity(0.12))
        case .outlined: AnyShapeStyle(Color(.secondarySystemGroupedBackground))
        }
    }

    private var iconBackground: Color {
        switch kind {
        case .filled: .white.opacity(0.2)
        case .tinted(let c), .outlined(let c): c.opacity(0.14)
        }
    }

    private var stroke: Color {
        if case .outlined(let c) = kind { return c.opacity(0.35) }
        return .clear
    }

    private var shadow: Color {
        if case .filled(let c) = kind { return c.opacity(0.3) }
        return .clear
    }
}

/// Square action tile for quick-action grids.
struct ActionTile: View {
    let title: String
    let symbol: String
    let tint: Color
    var filled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(filled ? .white : tint)
                .frame(width: 48, height: 48)
                .background(filled ? Color.white.opacity(0.2) : tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Text(title)
                .font(.headline)
                .foregroundStyle(filled ? .white : .primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(filled ? AnyShapeStyle(tint.gradient) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)))
        }
        .shadow(color: filled ? tint.opacity(0.3) : .black.opacity(0.05), radius: 12, y: 5)
    }
}

// MARK: - Voice

struct SpeakIcon: View {
    let isLoading: Bool
    let isPlaying: Bool
    var tint: Color = .white
    var size: CGFloat = 22

    var body: some View {
        Group {
            if isLoading {
                ProgressView().tint(tint)
            } else {
                Image(systemName: isPlaying ? "speaker.wave.3.fill" : "play.fill")
                    .font(.system(size: size, weight: .bold))
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(tint)
            }
        }
        .frame(minWidth: size + 8, minHeight: size + 8)
    }
}

/// Round play/stop button that speaks `text` (Gemini voice). Tap again to stop.
struct SpeakButton: View {
    let text: String
    let id: String
    var language: Language? = nil
    var tint: Color = Theme.brand
    var diameter: CGFloat = 56
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker

    var body: some View {
        let playing = speaker.playingID == id
        Button {
            Task { await speaker.toggle(text, id: id, lang: language ?? app.language, api: app.api) }
        } label: {
            SpeakIcon(isLoading: speaker.loadingID == id, isPlaying: playing, size: diameter * 0.38)
                .frame(width: diameter, height: diameter)
                .background((playing ? Color.green : tint).gradient, in: .circle)
                .shadow(color: tint.opacity(0.3), radius: 8, y: 4)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(playing ? "Stop" : "Listen")
    }
}

// MARK: - Small pieces

struct Chip: View {
    let text: String
    let symbol: String
    let color: Color

    var body: some View {
        Label {
            Text(text).foregroundStyle(.primary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(color.opacity(0.12), in: Capsule())
    }
}

struct SectionHeader: View {
    let title: String
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let symbol { Image(systemName: symbol).foregroundStyle(Theme.brand) }
            Text(title).font(.title3.bold())
            Spacer()
        }
        .padding(.top, 6)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Friendly empty state with an optional action.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @ScaledMetric private var iconSize = 44.0

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: iconSize))
                .foregroundStyle(Theme.brand)
                .frame(width: 96, height: 96)
                .background(Theme.brand.opacity(0.1), in: .circle)
                .accessibilityHidden(true)
            Text(title).font(.title3.bold()).multilineTextAlignment(.center)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle).font(.headline).padding(.horizontal, 24).frame(minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brand)
                .clipShape(Capsule())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
    }
}

/// Compact language switcher (glyph + native name) for toolbars and headers.
struct LanguageMenu: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Menu {
            Picker("Language", selection: $app.language) {
                ForEach(Language.allCases) { lang in
                    Text("\(lang.nativeName)  ·  \(lang.rawValue)").tag(lang)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(app.language.glyph).font(.headline)
                    .frame(width: 26, height: 26)
                    .background(Theme.brand.opacity(0.15), in: .circle)
                Text(app.language.nativeName).font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.down").font(.caption2.bold())
            }
            .foregroundStyle(Theme.brand)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.brand.opacity(0.1), in: Capsule())
        }
        .accessibilityLabel("Language, \(app.language.rawValue)")
    }
}
