# ArogyaSaathi: context for the coding agent

Read this before writing code. Hackathon: Gemini 4 Sprints, Bengaluru, 27 Nov 2026. Submission 28 Nov 11:59 PM IST.

## Product in one line
A patient in rural Karnataka (e.g. Lakshmamma, 62, cannot read) points her phone at a handwritten prescription. The app lists each medicine, explains it aloud in simple Kannada or Hindi, sets dose reminders, and alerts her ASHA health worker if she reports danger signs.

## MVP: build in this order, one feature at a time, keep the app building after each
| # | Feature | Done when |
|---|---------|-----------|
| 1 | Snap and read | Photo (camera or library) → backend → list of medicine cards (name, purpose, dose, times, food timing, days) |
| 2 | Explain by voice | Each card has a big play button that speaks `explanation_local`; Kannada/Hindi switch at the top |
| 3 | Reminders | "Set reminders" schedules a local notification for every time in every medicine's `times` |
| 4 | Red-flag alert | Symptom text box; danger words (chest pain, breathlessness, fainting, heavy bleeding, seizure, very high fever, pregnancy with bleeding or severe headache) show a red warning, Call 108, and nearest health centre on a map |
| 5 | Nice to have | ASHA web page, Gemini Live voice chat. Only if 1 to 4 work on the phone |

Out of scope: login, accounts, Android, offline mode, real patient data, any diagnosis.

## Repo layout (MVVM)
- `main.py`: FastAPI backend on Cloud Run. Do not change its JSON shape without updating `Core/Models`.
- `ios/project.yml`: XcodeGen spec (sources = `ios/ArogyaSaathi`, icon, launch colour, Info.plist keys). After adding/removing a Swift file run `cd ios && xcodegen`. Never hand-edit the `.xcodeproj`.
- `ios/ArogyaSaathi/App/`: `ArogyaSaathiApp` (entry), `AppModel` (language, onboarding, API, store), `RootView` (splash → onboarding → tabs).
- `ios/ArogyaSaathi/Core/Models/`: `Language` (English/Kannada/Hindi, `t(en, kn, hi)`), `Prescription` + `Medicine` + `DoseSlot`, `HealthChecks`.
- `ios/ArogyaSaathi/Core/Networking/APIClient.swift`: the only place that talks to the backend.
- `ios/ArogyaSaathi/Core/Services/`: `Speaker` (Gemini TTS, on-device fallback), `PrescriptionStore` (saved prescriptions + doses taken, on-device JSON), `ReminderService`, `AudioRecorder`, `LocationService`.
- `ios/ArogyaSaathi/Core/DesignSystem/`: `Theme` (colours, `.card()`), `Components` (BigButtonLabel, ActionTile, SpeakButton, Chip, EmptyStateView, LanguageMenu, PressableStyle). Reuse these; do not restyle per screen.
- `ios/ArogyaSaathi/Features/<Feature>/`: one folder per feature with its View(s) and `@Observable` ViewModel: Splash, Onboarding, Main (tabs), Home, Scan, Today, Health, SymptomCheck, TeachBack, Reminders, Settings.
- Every user-facing string goes through `lang.t("English", "ಕನ್ನಡ", "हिंदी")`.

## Backend API (base URL in `Config.baseURL`)
`POST /read-prescription`: multipart: `image` (JPEG, about 0.6 quality, max side 1600 px), `lang` ("Kannada" or "Hindi"). Returns:
```json
{
  "medicines": [{
    "name": "Amoxicillin 500mg", "purpose": "...", "dose": "1 capsule",
    "times": ["08:00", "20:00"], "with_food": "before|after|any|unknown",
    "duration_days": 5, "explanation_local": "simple sentences in Kannada or Hindi"
  }],
  "unclear_items": ["anything it could not read or that looks wrong"],
  "warning": "safety note in the chosen language"
}
```
Swift decodes with `.convertFromSnakeCase` (`with_food` → `withFood`).

`POST /speak`: multipart `text`, `lang` → `audio/wav` (Gemini TTS). The app speaks with `AVSpeechSynthesizer` first and falls back to this when there is no on-device voice (common for Kannada).

`POST /check-symptoms`: multipart `symptoms`, `lang`, `household` → `{risk: high|medium|low, confidence, advice_local, alert_sent, decided_by, latency_ms}`. Gemini Decision 1 (Decisions API) scores it in about a second; a danger-word list always forces "high"; unsure (< 75%) or API down goes to the ASHA ("medium"), never "low". High/medium writes `{household, symptoms, risk, time}` to Firestore `alerts`. Rules tested in `test_risk.py`. iOS screen: `ios/SymptomCheckView.swift`.

`POST /teach-back`: multipart `audio` (m4a/wav), `medicines` (JSON list of {name, times, with_food}), `lang` → `{heard_speech, medicines[{index, understood, probability}], understood_count, total, latency_ms}`. One Decisions API call with the audio plus one yes/no question per medicine. iOS: `ios/TeachBack.swift` (recording is deleted after sending).

Reminders: `ios/Reminders.swift`, daily local notifications per dose time; each plays a Gemini TTS clip saved in Library/Sounds; reminders past `duration_days` are removed at app start.

Backend model: `gemini-4-neon` with `thinking_level=low` (env `MODEL`, `THINKING`). Live at the Cloud Run URL in `Config.baseURL`. The Gemini key lives only on the server; the iOS app never calls Gemini directly and never contains a key.

## iOS rules
- Swift + SwiftUI, iOS 17+, iPhone only. No third-party packages (no Firebase SDK, no Alamofire). Use URLSession, PhotosUI, AVFoundation, UserNotifications, MapKit, CoreLocation.
- Built for someone who cannot read well: large type, big tap targets (44 pt or more), icons next to text, few words, one main action per screen.
- Support Dynamic Type (no fixed font sizes), VoiceOver labels on every button and image, Dark Mode. Kannada and Hindi text must not be truncated.
- Ask for notification permission only when the user taps "Set reminders"; camera only when they tap the camera button. Handle "denied" with a friendly message.
- Show `unclear_items` prominently in an orange box saying "Please confirm with your doctor or pharmacist". This is a feature, not an error.
- Show loading state while the backend works (it takes 5 to 20 s) and a clear retry on error.
- Keep the code simple: small views, no extra architecture layers, no abstractions "for later".

## Safety rules (never break)
- Never diagnose. Never change, suggest or calculate a dose. Only explain what the doctor already wrote.
- A high-risk symptom alert must never depend on the model alone: keep a hard-coded danger-word list in the app.
- Use only sample or fake prescriptions. No real patient photos or names in code, tests or screenshots.
- Do not store photos. Do not log personal data.

## Gemini 4 API rules (from the official hackathon guide)
- Model IDs: `gemini-4-neon` (main), `gemini-4-hydrogen` (fast), `gemini-4-carbon` (deep), `gemini-decision-1` (Decisions API for yes/no, choice and rubric scoring).
- Do not pass temperature, top_p, top_k or thinking budgets to Gemini 4 models. Use `thinking_level` only ("low", "medium", "high", "xhigh"); never "minimal".
- Use structured output (response schema) or Decisions API questions; never ask the model to write raw JSON in prose.
- No mocked responses in the demo. Everything shown must be live.

## How to check your work
- iOS build: `cd ios && xcodegen && xcodebuild -project ArogyaSaathi.xcodeproj -scheme ArogyaSaathi -destination 'generic/platform=iOS Simulator' -quiet build CODE_SIGNING_ALLOWED=NO`
- Backend: `set -a && source .env && set +a && venv/bin/uvicorn main:app --host 0.0.0.0 --port 8000`
- Fix every build error before moving to the next feature. Run it on the iPhone after each feature.
