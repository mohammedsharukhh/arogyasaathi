# ArogyaSaathi

Health help in your language. Point the phone camera at a prescription, and ArogyaSaathi reads it with Gemini, explains each medicine in simple Kannada or Hindi, speaks it aloud, and sets reminders.

Built for the Gemini 4 Sprints (Google DeepMind and Google Cloud), Bengaluru, 27 November 2026.

> Guidance only, never a diagnosis. Unclear or unusual items are flagged so the patient confirms with a doctor or pharmacist. All prescriptions used in this project are samples, not real patient data.

## What works

| Feature | Status |
| --- | --- |
| Read a prescription photo (handwritten or printed) into structured JSON | Working |
| Explain each medicine in simple Kannada / Hindi | Working |
| Speak the explanation aloud (Gemini TTS, on-device voice fallback) | Working |
| Flag unusual medicines (e.g. an injection-only drug written as a tablet) | Working |
| Dose reminders | In progress |
| Nearest health centre on a map, directions, call 108 (Apple MapKit) | Built, testing |
| Red-flag symptom alert to ASHA worker | In progress |

## Google stack

- Gemini API (multimodal vision + structured JSON output) via `google-genai`
- Gemini text-to-speech
- Planned: Cloud Run, Firebase Firestore

## Run the backend

```bash
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
echo 'GEMINI_API_KEY=your-key' > .env   # gitignored
set -a && source .env && set +a
python check_access.py          # which Gemini 4 models + Decisions API this key reaches
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

Model: `gemini-4-neon` by default (override with `MODEL=...`). If the key has no Gemini 4 access, it falls back to Hydrogen, then Gemini 3.x Flash.

Test:

```bash
curl -s -F "image=@rx.jpg;type=image/jpeg" -F "lang=Kannada" http://127.0.0.1:8000/read-prescription
curl -s -F "text=ನಮಸ್ಕಾರ" -F "lang=Kannada" http://127.0.0.1:8000/speak -o hello.wav
```

## iOS app

SwiftUI app (iOS 17+). Generate the Xcode project with `cd ios && xcodegen` (`brew install xcodegen`), then open `ArogyaSaathi.xcodeproj`. Set `Config.baseURL` in `ios/ArogyaSaathi.swift` to the Mac's Wi-Fi IP (`ipconfig getifaddr en0`).

Info.plist keys (camera, location, local network, ATS for the local demo server) live in `ios/project.yml`.
