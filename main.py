import base64
import io
import json
import os
import time
import wave
from datetime import datetime, timezone
from typing import Literal

from fastapi import FastAPI, UploadFile, Form, HTTPException
from fastapi.responses import Response
from google import genai
from google.genai import types, errors
from pydantic import BaseModel

# Gemini 4 Neon reads the photo; if the key has no Gemini 4 access (429 limit 0),
# is busy (503) or the model is unknown (404), the list falls back in order.
MODEL = os.environ.get("MODEL", "gemini-4-neon")
# Low thinking: same medicines as high on our samples, about 18 s instead of 33 s. Hydrogen is 9 s but missed unclear items.
THINKING = os.environ.get("THINKING", "low")
FALLBACKS = [MODEL, "gemini-4-hydrogen", "gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.6-flash",
             "gemini-3.5-flash-lite", "gemini-3.1-flash-lite"]
RETRY_ROUNDS = 2          # go through the whole list this many times
RETRY_WAIT_SECONDS = 4    # pause between rounds
TTS_MODELS = ["gemini-3.8-flash-tts", "gemini-2.5-flash-preview-tts", "gemini-3.1-flash-tts-preview"]

# v1beta is needed for speech (TTS) settings and the newest/preview models.
client = genai.Client(api_key=os.environ["GEMINI_API_KEY"],
                      http_options=types.HttpOptions(api_version="v1beta"))
decisions_client = genai.Client(api_key=os.environ["GEMINI_API_KEY"],
                                http_options=types.HttpOptions(api_version="v1beta"))
app = FastAPI()


class Medicine(BaseModel):
    name: str
    purpose: str
    dose: str
    times: list[str]                                  # 24h, e.g. ["08:00", "20:00"]
    with_food: Literal["before", "after", "any", "unknown"]
    duration_days: int | None
    explanation_local: str


class Prescription(BaseModel):
    medicines: list[Medicine]
    unclear_items: list[str]
    warning: str


PROMPT = """You help patients in rural India understand a prescription photo.
Read every medicine, even if handwritten. For each, give purpose, dose,
times of day (24h), food timing and duration.
with_food must be exactly one of: before, after, any, unknown.
Write explanation_local in {lang}, in very simple spoken words for someone who
cannot read well. Write numbers as words, not digits. Use only the script of {lang}
(for Kannada, only Kannada letters; never mix in Telugu or other scripts).
Never diagnose and never change a dose.
If a medicine name, strength or form looks unusual or does not match what you
know (for example an injection-only drug written as a tablet), still list it,
but ALSO add it to unclear_items with the reason, and tell the patient to
confirm with their doctor or pharmacist.
If anything is hard to read, add it to unclear_items.
Write warning and every unclear_items entry in {lang} too, in very simple words.
If the image is not a prescription, return an empty medicines list and say so in warning."""


def call_with_fallback(models, **kwargs):
    last_error = None
    for round_no in range(RETRY_ROUNDS):
        if round_no:
            print(f"all busy, waiting {RETRY_WAIT_SECONDS}s and trying again")
            time.sleep(RETRY_WAIT_SECONDS)
        for model in dict.fromkeys(models):  # keeps order, drops duplicates
            try:
                resp = client.models.generate_content(model=model, **kwargs)
                print(f"answered by {model}")
                return resp
            except errors.APIError as e:
                if e.code in (429, 503, 404):
                    print(f"{model} unavailable ({e.code}), trying next model")
                    last_error = e
                    continue
                raise HTTPException(status_code=502, detail=f"Gemini error: {e.message}")
    raise HTTPException(status_code=503,
                        detail=f"All models busy, please try again in a minute ({last_error.message})")


@app.post("/read-prescription")
async def read_prescription(image: UploadFile, lang: str = Form("Kannada")):
    img = await image.read()
    resp = call_with_fallback(
        FALLBACKS,
        contents=[types.Part.from_bytes(data=img, mime_type=image.content_type or "image/jpeg"),
                  PROMPT.format(lang=lang)],
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=Prescription,
            thinking_config=types.ThinkingConfig(thinking_level=THINKING)),
    )
    return resp.parsed


@app.post("/speak")
async def speak(text: str = Form(...), lang: str = Form("Kannada")):
    """Returns a WAV file of the text spoken slowly and clearly in the given language."""
    resp = call_with_fallback(
        TTS_MODELS,
        contents=f"Read this aloud slowly and clearly in {lang}, like a kind nurse: {text}",
        config=types.GenerateContentConfig(
            response_modalities=["AUDIO"],
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name="Kore")))),
    )
    pcm = resp.candidates[0].content.parts[0].inline_data.data  # 16-bit mono PCM, 24 kHz
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(24000)
        w.writeframes(pcm)
    return Response(content=buf.getvalue(), media_type="audio/wav")


# --- Red-flag symptom check: Gemini Decision 1 scores it in about a second, keywords are the safety net ---

# Words that always mean "danger", so a high-risk alert never depends on the model alone.
DANGER_WORDS = [
    "chest pain", "breath", "faint", "unconscious", "bleeding", "seizure", "fits", "convulsion", "very high fever",
    "ಎದೆ ನೋವು", "ಉಸಿರಾಟ", "ಉಸಿರು ಕಟ್ಟ", "ಮೂರ್ಛೆ", "ಪ್ರಜ್ಞೆ ತಪ್ಪ", "ರಕ್ತಸ್ರಾವ", "ರಕ್ತ ಬರ", "ಸೆಳೆತ", "ಫಿಟ್ಸ್",
    "सीने में दर्द", "छाती में दर्द", "सांस", "साँस", "बेहोश", "खून", "दौरा",
]

SYMPTOM_QUESTIONS = {
    "danger": {"type": "noul", "instructions":
        "Does the patient describe a danger sign: chest pain, breathlessness, fainting, heavy bleeding, seizures, "
        "very high fever, or pregnancy with bleeding or severe headache?"},
    "route": {"type": "choice", "instructions": "Who should handle what the patient describes?", "criteria": {
        "call_108": "Emergency: needs an ambulance or hospital right now.",
        "asha_today": "Needs a health worker (ASHA) visit or a clinic check today.",
        "home_care": "Mild: rest, fluids, keep taking prescribed medicines, watch for changes.",
        "other": "Not about health, or too unclear to judge."}},
}

ADVICE = {
    "high": {"Kannada": "ಇದು ಅಪಾಯದ ಲಕ್ಷಣ. ಈಗಲೇ 108 ಗೆ ಕರೆ ಮಾಡಿ ಅಥವಾ ಹತ್ತಿರದ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ.",
             "Hindi": "यह खतरे का संकेत है। अभी 108 पर कॉल करें या पास के अस्पताल जाएँ।"},
    "medium": {"Kannada": "ಇಂದೇ ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಭೇಟಿ ಮಾಡಿ. ತೊಂದರೆ ಹೆಚ್ಚಾದರೆ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
               "Hindi": "आज ही अपनी आशा दीदी से मिलें। तकलीफ़ बढ़े तो 108 पर कॉल करें।"},
    "low": {"Kannada": "ವಿಶ್ರಾಂತಿ ಮಾಡಿ, ನೀರು ಕುಡಿಯಿರಿ, ಔಷಧಿ ಸಮಯಕ್ಕೆ ತೆಗೆದುಕೊಳ್ಳಿ. ತೊಂದರೆ ಹೆಚ್ಚಾದರೆ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಕೇಳಿ.",
            "Hindi": "आराम करें, पानी पिएँ, दवा समय पर लें। तकलीफ़ बढ़े तो आशा दीदी से पूछें।"},
}

MIN_CONFIDENCE = 0.75  # below this, a human (the ASHA) decides


def risk_level(route: str | None, confidence: float, danger: float, keyword_hit: bool) -> str:
    """Keywords and the model can only raise the risk; anything unsure goes to the ASHA, never to 'low'."""
    if keyword_hit or route == "call_108" or danger >= 0.8:
        return "high"
    if route in (None, "asha_today", "other") or confidence < MIN_CONFIDENCE or danger >= 0.5:
        return "medium"
    return "low"


_firestore = None


def send_asha_alert(household: str, symptoms: str, risk: str) -> bool:
    """Best effort: the patient's advice must not fail because the alert store is down."""
    global _firestore
    try:
        if _firestore is None:
            from google.cloud import firestore
            _firestore = firestore.Client()
        _firestore.collection("alerts").add({"household": household, "symptoms": symptoms[:500],
                                             "risk": risk, "time": datetime.now(timezone.utc)})
        return True
    except Exception as e:  # no credentials locally, network, permissions
        print(f"ASHA alert not saved: {e}")
        return False


@app.post("/check-symptoms")
async def check_symptoms(symptoms: str = Form(..., max_length=1000), lang: str = Form("Kannada"),
                         household: str = Form("demo-household", max_length=100)):
    keyword_hit = any(w in symptoms.lower() for w in DANGER_WORDS)
    route, confidence, danger = None, 0.0, 0.0
    started = time.time()
    try:
        d = decisions_client.decisions.create(model="gemini-decision-1",
                                              input=[{"type": "text", "text": symptoms}],
                                              questions=SYMPTOM_QUESTIONS)
        route, confidence = d.answers["route"].choice, d.answers["route"].confidence
        danger = d.answers["danger"].noul
    except errors.APIError as e:
        print(f"Decisions API failed ({e.code}); using keywords only")
    risk = risk_level(route, confidence, danger, keyword_hit)
    alert_sent = send_asha_alert(household, symptoms, risk) if risk != "low" else False
    return {"risk": risk, "route": route, "confidence": round(confidence, 3), "danger_probability": round(danger, 3),
            "keyword_hit": keyword_hit, "advice_local": ADVICE[risk].get(lang, ADVICE[risk]["Kannada"]),
            "alert_sent": alert_sent, "decided_by": "gemini-decision-1" if route else "keywords",
            "latency_ms": int((time.time() - started) * 1000)}


# --- Teach-back: the patient says how she will take her medicines; Gemini Decision 1 checks each one ---

AUDIO_TYPES = {"audio/m4a", "audio/mp4", "audio/aac", "audio/wav", "audio/x-wav", "audio/mpeg", "audio/webm", "audio/ogg"}


@app.post("/teach-back")
async def teach_back(audio: UploadFile, medicines: str = Form(..., max_length=20000), lang: str = Form("Kannada")):
    try:
        meds = json.loads(medicines)
        assert isinstance(meds, list) and 0 < len(meds) <= 12 and all(isinstance(m.get("name"), str) for m in meds)
    except Exception:
        raise HTTPException(status_code=400, detail="medicines must be a JSON list of {name, times, with_food}")
    data = await audio.read()
    if not data or len(data) > 10_000_000:
        raise HTTPException(status_code=400, detail="audio must be 1 byte to 10 MB")
    mime = (audio.content_type or "audio/m4a").lower()
    if mime not in AUDIO_TYPES:
        raise HTTPException(status_code=400, detail=f"unsupported audio type {mime}")
    mime = {"audio/mp4": "audio/m4a", "audio/x-wav": "audio/wav"}.get(mime, mime)

    questions = {"speech": {"type": "noul", "instructions": "Is this a person talking about taking medicines (not silence or noise)?"}}
    for i, m in enumerate(meds):
        times = ", ".join(map(str, m.get("times") or [])) or "as written by the doctor"
        food = m.get("with_food", "unknown")
        food_rule = "" if food in ("any", "unknown") else f" and says {food} food"
        questions[f"m{i}"] = {"type": "noul", "instructions":
            f"Does the patient correctly say when to take {m['name']}? Correct times (24h): {times}{food_rule}. "
            "Morning is 04-11, afternoon 11-16, evening 16-20, night 20-04. Yes only if the medicine is mentioned "
            "and its times of day are right; small wording differences or the local name of the medicine are fine."}

    started = time.time()
    try:
        d = decisions_client.decisions.create(model="gemini-decision-1", questions=questions, input=[
            {"type": "audio", "data": base64.b64encode(data).decode(), "mime_type": mime},
            {"type": "text", "text": f"A patient explains in {lang} how they will take their prescription."}])
    except errors.APIError as e:
        raise HTTPException(status_code=502, detail=f"Gemini error: {e.message}")

    results = [{"index": i, "understood": d.answers[f"m{i}"].noul >= 0.5,
                "probability": round(d.answers[f"m{i}"].noul, 3), "confidence": round(d.answers[f"m{i}"].confidence, 3)}
               for i in range(len(meds))]
    return {"heard_speech": d.answers["speech"].noul >= 0.5, "medicines": results,
            "understood_count": sum(r["understood"] for r in results), "total": len(results),
            "latency_ms": int((time.time() - started) * 1000)}
