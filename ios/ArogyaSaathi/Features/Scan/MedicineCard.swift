import SwiftUI

/// One medicine: colour + form icon, the explanation with a play button, dose-time pictures and chips.
struct MedicineCard: View {
    let medicine: Medicine
    let index: Int
    let voiceLanguage: Language
    @Environment(AppModel.self) private var app
    @ScaledMetric private var badge = 54.0

    var body: some View {
        let lang = app.language
        let tint = Theme.medicineColor(index)
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: medicine.formSymbol)
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: badge, height: badge)
                        .background(tint.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Text("\(index + 1)")
                        .font(.caption.bold())
                        .foregroundStyle(tint)
                        .frame(width: 22, height: 22)
                        .background(.white, in: .circle)
                        .offset(x: 6, y: 6)
                }
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(medicine.name).font(.title3.bold())
                    HStack(spacing: 6) {
                        Text(medicine.formName(lang))
                            .font(.caption.bold())
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(tint.opacity(0.12), in: Capsule())
                        Text(medicine.purpose).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
            }

            HStack(alignment: .top, spacing: 12) {
                Text(medicine.explanationLocal)
                    .font(.body)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                SpeakButton(text: medicine.explanationLocal, id: "med-\(index)", language: voiceLanguage, tint: tint)
            }
            .padding(14)
            .background(tint.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            DoseStrip(medicine: medicine)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips(lang, tint: tint) }
                VStack(alignment: .leading, spacing: 8) { chips(lang, tint: tint) }
            }
        }
        .card()
        .overlay { RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(tint.opacity(0.2), lineWidth: 1.5) }
    }

    @ViewBuilder
    private func chips(_ lang: Language, tint: Color) -> some View {
        let food = medicine.food(lang)
        Chip(text: medicine.dose, symbol: "pills", color: tint)
        Chip(text: food.text, symbol: food.symbol, color: .orange)
        if let days = medicine.durationDays {
            Chip(text: lang.t("\(days) days", "\(days) ದಿನ", "\(days) दिन"), symbol: "calendar", color: .blue)
        }
        ForEach(medicine.otherTimes, id: \.self) { Chip(text: $0, symbol: "clock", color: .gray) }
    }
}

/// Four picture tiles (sunrise, sun, sunset, moon); lit ones are when to take the medicine.
struct DoseStrip: View {
    let medicine: Medicine
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let lang = app.language
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(DoseSlot.allCases, id: \.self) { slot in
                let time = medicine.time(in: slot)
                let active = time != nil
                VStack(spacing: 4) {
                    Image(systemName: slot.symbol).font(.title2).symbolRenderingMode(.multicolor)
                    Text(slot.label(lang)).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    Text(time ?? "—").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(active ? slot.color.opacity(0.18) : Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(active ? slot.color : .clear, lineWidth: 1.5)
                }
                .overlay(alignment: .topTrailing) {
                    if active {
                        Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(.green).padding(4)
                    }
                }
                .opacity(active ? 1 : 0.4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(active ? "\(slot.label(.english)), take at \(time ?? "")" : "\(slot.label(.english)), not needed")
            }
        }
    }
}
