# ArogyaSaathi

**Health help in your language.** A rural patient points her phone at a handwritten prescription. ArogyaSaathi reads every medicine with **Gemini 4 Neon**, explains it aloud in simple **Kannada, Hindi, or English** via **Gemini TTS**, sets daily dose reminders, checks her understanding with voice teach-back, identifies medicine strips by photo, and alerts her **ASHA community health worker** in real time on danger signs.

Built for **Gemini 4 Sprints (Google DeepMind & Google Cloud)**, Bengaluru, November 2026.

- **Live Web Demo (Cloud Run):** https://arogyasaathi-api-111263466424.asia-south1.run.app/
- **Live ASHA Worker Dashboard:** https://arogyasaathi-api-111263466424.asia-south1.run.app/asha

> **Safety notice:** Guidance only, never a diagnosis. Never suggests or changes doses — only explains what the doctor already wrote. Unclear or unusual items (e.g., an injection-only drug written as a tablet) are flagged in an orange box to confirm with a doctor or pharmacist. Photos and voice answers are never stored. All prescriptions used are samples, not real patient data.

---

## Features (Live on iOS, Android, and Web)

| Feature | How it works |
| --- | --- |
| **Snap & read prescription** | Photo (document scanner / camera / gallery) → **Gemini 4 Neon** structured JSON (`medicines`, `unclear_items`, `warning`) with `thinking_level=low` |
| **Explain aloud in local language** | Simple Kannada, Hindi, or English spoken via **Gemini TTS** (`Sulafat` warm voice) with on-device offline TTS fallback |
| **Unclear / unusual medicine check** | Prominent orange warning card with spoken alert whenever handwriting is hard to read or a drug form looks unusual |
| **Daily dose reminders & Today tracker** | Local daily notifications with **Taken ✓** and **In 10 min** snooze actions + visual 4-slot dose strip (Morning / Afternoon / Evening / Night) + WhatsApp family share |
| **Voice Teach-Back ("Now you tell us")** | Patient speaks back how she will take her medicines; **Gemini Decision 1** grades each medicine from audio and replays missed schedules |
| **"Which medicine is this?"** | Snap a medicine strip/bottle; **Gemini Decision 1** matches it to the color-coded prescription and speaks when to take it |
| **Red-flag symptom check & ASHA alerts** | **Gemini Decision 1** + hard-coded offline danger-word safety net → Call 108, nearest government PHC (**Google Places API**), and live alert written to **Firestore** |
| **ASHA Live Dashboard (`/asha`)** | Access-code-protected live web dashboard polling Firestore alerts with high/medium counters and "Mark visited" workflow |

---

## Google Stack

- **Gemini 4 Neon** (`gemini-4-neon`, `thinking_level=low`) — multimodal prescription vision + Pydantic structured output via `google-genai`
- **Gemini Decision 1** (`gemini-decision-1`, Decisions API) — red-flag symptom triage, audio teach-back grading, and strip-to-prescription matching
- **Gemini TTS** (`gemini-3.8-flash-tts`) — natural Kannada, Hindi, and English voice explanations
- **Google Cloud Run** (`asia-south1`) — FastAPI backend + live web demo + ASHA dashboard
- **Firebase Firestore** — real-time ASHA worker alert persistence
- **Google Places API (New)** — nearest government Primary Health Centres (PHCs) & hospitals (filtering out pharmacy-only shops)
- **Google ML Kit Document Scanner** — paper edge detection and flattening on Android

---

## Repository Layout

- `main.py` — FastAPI backend deployed on Cloud Run (`/`, `/asha`, `/read-prescription`, `/speak`, `/check-symptoms`, `/teach-back`, `/identify-medicine`, `/nearby-centres`, `/alerts`)
- `index.html` — Live browser demo served at `/` on Cloud Run
- `asha.html` — Live ASHA worker alert dashboard served at `/asha`
- `test_risk.py` — Unit tests for red-flag triage safety rules, distance math, Places filters, and TTS input
- `ios/` — Native iOS 17+ SwiftUI app (MVVM, XcodeGen, zero third-party packages, Dynamic Type & VoiceOver)
- `android/` — Native Android Jetpack Compose app (Material 3, ML Kit Document Scanner, `AlarmManager` notifications, 3 languages)

---

## Running Locally

### Backend (FastAPI)
```bash
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
echo 'GEMINI_API_KEY=your-key' > .env   # gitignored
set -a && source .env && set +a
python check_access.py                  # verifies Gemini 4 models + Decisions API
python test_risk.py                     # runs red-flag safety tests
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

### iOS app
```bash
cd ios && xcodegen
open ArogyaSaathi.xcodeproj
```
*(Points to the live Cloud Run backend in `ios/ArogyaSaathi/Core/Networking/APIClient.swift`.)*

### Android app
```bash
cd android && ./gradlew :app:assembleDebug
```
*(Points to the live Cloud Run backend in `android/app/src/main/java/com/arogyasaathi/app/core/network/Config.kt`.)*
