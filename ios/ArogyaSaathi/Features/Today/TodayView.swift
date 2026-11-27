import SwiftUI

/// Today's doses by time of day; tick each one when taken.
struct TodayView: View {
    @Environment(AppModel.self) private var app
    @State private var vm = TodayViewModel()
    @State private var showIdentify = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        let lang = app.language
        let store = app.store
        let progress = vm.progress(store)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if progress.total == 0 {
                        EmptyStateView(symbol: "calendar.badge.clock",
                                       title: lang.t("No doses yet", "ಇನ್ನೂ ಯಾವುದೇ ಡೋಸ್ ಇಲ್ಲ", "अभी कोई खुराक नहीं"),
                                       message: lang.t("Scan a prescription and your daily doses will appear here.",
                                                       "ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ, ನಿಮ್ಮ ದಿನದ ಡೋಸ್‌ಗಳು ಇಲ್ಲಿ ಕಾಣುತ್ತವೆ.",
                                                       "पर्ची स्कैन करें, आपकी रोज़ की खुराक यहाँ दिखेगी।"),
                                       actionTitle: lang.t("Scan a prescription", "ಚೀಟಿ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ", "पर्ची स्कैन करें")) {
                            app.selectedTab = .home
                        }
                        .card()
                    } else {
                        ProgressHeader(taken: progress.taken, total: progress.total)
                        shareRow(lang, taken: progress.taken, total: progress.total)
                        ForEach(vm.sections(store), id: \.slot) { section in
                            HStack(spacing: 10) {
                                Image(systemName: section.slot.symbol).symbolRenderingMode(.multicolor).font(.title3)
                                Text(section.slot.label(lang)).font(.title3.bold())
                                Spacer()
                                Text(section.doses.first?.time ?? "").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .padding(.top, 6)
                            .accessibilityAddTraits(.isHeader)
                            ForEach(section.doses) { dose in
                                DoseRow(dose: dose, taken: store.isTaken(dose)) { vm.toggle(dose, in: store) }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Today", "ಇಂದು", "आज"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showIdentify = true } label: { Image(systemName: "pills.circle.fill") }
                        .accessibilityLabel("Which medicine is this?")
                }
                ToolbarItem(placement: .primaryAction) { LanguageMenu() }
            }
            .sheet(isPresented: $showIdentify) { IdentifyMedicineView() }
        }
    }

    /// "Amma took 3 of 4 doses today" for a worried son or daughter, via WhatsApp or any app.
    @ViewBuilder
    private func shareRow(_ lang: Language, taken: Int, total: Int) -> some View {
        let missed = app.store.doses().filter { !app.store.isTaken($0) }.map { "\($0.time) \($0.medicine.name)" }
        let text = lang.t("ArogyaSaathi: today \(taken) of \(total) doses taken ✓", "ಆರೋಗ್ಯಸಾಥಿ: ಇಂದು \(total) ರಲ್ಲಿ \(taken) ಡೋಸ್ ತೆಗೆದುಕೊಂಡಿದ್ದಾರೆ ✓",
                          "आरोग्यसाथी: आज \(total) में से \(taken) खुराक ली गई ✓")
            + (missed.isEmpty ? "" : "\n" + lang.t("Still to take: ", "ಇನ್ನೂ ಬಾಕಿ: ", "अभी बाकी: ") + missed.joined(separator: ", "))
        HStack(spacing: 10) {
            if let wa = AppModel.whatsAppURL(app.familyPhone, text: text) {
                Button { openURL(wa) } label: {
                    Label(lang.t("Send to \(app.familyName.isEmpty ? "family" : app.familyName)",
                                 "\(app.familyName.isEmpty ? "ಮನೆಯವರಿಗೆ" : app.familyName) ಕಳುಹಿಸಿ",
                                 "\(app.familyName.isEmpty ? "परिवार को" : app.familyName) भेजें"),
                          systemImage: "paperplane.fill")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            ShareLink(item: text) {
                Label(lang.t("Share", "ಹಂಚಿಕೊಳ್ಳಿ", "शेयर करें"), systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.bordered)
        }
        .font(.subheadline.weight(.semibold))
    }
}

private struct ProgressHeader: View {
    let taken: Int
    let total: Int
    @Environment(AppModel.self) private var app

    var body: some View {
        let lang = app.language
        let fraction = Double(taken) / Double(max(total, 1))
        let done = taken == total
        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(.white.opacity(0.25), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(.white, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.smooth, value: fraction)
                VStack(spacing: 0) {
                    Text("\(taken)/\(total)").font(.title2.bold().monospacedDigit())
                    Text(lang.t("doses", "ಡೋಸ್", "खुराक")).font(.caption)
                }
            }
            .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: 6) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(lang.locale)))
                    .font(.subheadline).opacity(0.85)
                Text(done ? lang.t("All done today!", "ಇಂದಿನ ಎಲ್ಲಾ ಡೋಸ್ ಮುಗಿದಿದೆ!", "आज की सारी खुराक हो गई!")
                          : lang.t("Keep going", "ಮುಂದುವರಿಸಿ", "ऐसे ही जारी रखें"))
                    .font(.title2.bold())
                Text(lang.t("Tick each medicine after you take it.", "ಔಷಧಿ ತೆಗೆದುಕೊಂಡ ನಂತರ ಗುರುತು ಹಾಕಿ.", "दवा लेने के बाद निशान लगाएँ।"))
                    .font(.footnote).opacity(0.85)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(done ? AnyShapeStyle(Color.green.gradient) : AnyShapeStyle(Theme.hero),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Theme.brand.opacity(0.3), radius: 16, y: 8)
        .accessibilityElement(children: .combine)
    }
}

private struct DoseRow: View {
    let dose: Dose
    let taken: Bool
    let toggle: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        let lang = app.language
        let tint = Theme.medicineColor(dose.medicineIndex)
        Button(action: toggle) {
            HStack(spacing: 14) {
                Image(systemName: dose.medicine.formSymbol)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(dose.medicine.name).font(.headline).strikethrough(taken, color: .secondary)
                    Text("\(dose.medicine.dose) · \(dose.medicine.food(lang).text)")
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: taken ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34))
                    .foregroundStyle(taken ? Color.green : Color.secondary.opacity(0.45))
                    .contentTransition(.symbolEffect(.replace))
            }
            .foregroundStyle(.primary)
            .card(padding: 14, corner: 20)
            .opacity(taken ? 0.75 : 1)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.success, trigger: taken) { _, new in new }
        .accessibilityLabel("\(dose.medicine.name), \(dose.time)")
        .accessibilityValue(taken ? "Taken" : "Not taken")
        .accessibilityHint("Double tap to mark as \(taken ? "not taken" : "taken")")
    }
}
