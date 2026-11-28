import base64
import io
import json
import math
import urllib.request
from concurrent.futures import ThreadPoolExecutor
import os
import time
import wave
from datetime import datetime, timezone
from typing import Literal

import hmac
import re
from pathlib import Path

from fastapi import FastAPI, UploadFile, Form, HTTPException, Header
from fastapi.responses import Response, HTMLResponse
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
# Warm, natural voice for elderly patients (Google calls Sulafat "warm"). Change without code via TTS_VOICE.
TTS_VOICE = os.environ.get("TTS_VOICE", "Sulafat")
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


def tts_input(text: str) -> str:
    """Exactly what the patient should hear, nothing else."""
    return text.strip()


@app.post("/speak")
async def speak(text: str = Form(...), lang: str = Form("Kannada")):
    """Returns a WAV file of the text spoken in a warm, natural voice.
    Only the text is sent: TTS models read any added instruction ("read this slowly...") out loud,
    and they reject separate style instructions. The language comes from the text itself."""
    resp = call_with_fallback(
        TTS_MODELS,
        contents=tts_input(text),
        config=types.GenerateContentConfig(
            response_modalities=["AUDIO"],
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name=TTS_VOICE)))),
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
    "high": {"English": "This is a danger sign. Call 108 now or go to the nearest hospital.",
             "Kannada": "ಇದು ಅಪಾಯದ ಲಕ್ಷಣ. ಈಗಲೇ 108 ಗೆ ಕರೆ ಮಾಡಿ ಅಥವಾ ಹತ್ತಿರದ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ.",
             "Hindi": "यह खतरे का संकेत है। अभी 108 पर कॉल करें या पास के अस्पताल जाएँ।"},
    "medium": {"English": "Please see your ASHA worker today. If it gets worse, call 108.",
               "Kannada": "ಇಂದೇ ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಭೇಟಿ ಮಾಡಿ. ತೊಂದರೆ ಹೆಚ್ಚಾದರೆ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
               "Hindi": "आज ही अपनी आशा दीदी से मिलें। तकलीफ़ बढ़े तो 108 पर कॉल करें।"},
    "low": {"English": "Rest, drink water and take your medicines on time. If it gets worse, ask your ASHA worker.",
            "Kannada": "ವಿಶ್ರಾಂತಿ ಮಾಡಿ, ನೀರು ಕುಡಿಯಿರಿ, ಔಷಧಿ ಸಮಯಕ್ಕೆ ತೆಗೆದುಕೊಳ್ಳಿ. ತೊಂದರೆ ಹೆಚ್ಚಾದರೆ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಕೇಳಿ.",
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


def alerts_db():
    global _firestore
    if _firestore is None:
        from google.cloud import firestore
        _firestore = firestore.Client()
    return _firestore


def send_asha_alert(household: str, symptoms: str, risk: str) -> bool:
    """Best effort: the patient's advice must not fail because the alert store is down."""
    try:
        alerts_db().collection("alerts").add({"household": household, "symptoms": symptoms[:500], "risk": risk,
                                              "status": "new", "time": datetime.now(timezone.utc)})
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


def parse_medicines(raw: str) -> list[dict]:
    """The app sends the patient's medicines back as JSON; validate before it reaches a prompt."""
    try:
        meds = json.loads(raw)
        assert isinstance(meds, list) and 0 < len(meds) <= 12
        assert all(isinstance(m, dict) and isinstance(m.get("name"), str) and len(m["name"]) <= 200 for m in meds)
        return meds
    except Exception:
        raise HTTPException(status_code=400, detail="medicines must be a JSON list of {name, ...} (1 to 12)")


@app.post("/teach-back")
async def teach_back(audio: UploadFile, medicines: str = Form(..., max_length=20000), lang: str = Form("Kannada")):
    meds = parse_medicines(medicines)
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


# --- Nearest health centres: Google Places API (New), key stays on the server ---

PLACES_URL = "https://places.googleapis.com/v1/places:searchText"
PLACES_FIELDS = ("places.id,places.displayName,places.formattedAddress,places.location,places.nationalPhoneNumber,"
                 "places.currentOpeningHours.openNow,places.googleMapsUri,places.rating,places.types")
GOVERNMENT_WORDS = ("primary health", "phc", "community health", "chc", "government", "govt", "district hospital",
                    "taluk hospital", "general hospital", "esi hospital")


def is_government(name: str) -> bool:
    """Free public facilities are what a rural patient usually needs first."""
    n = name.lower()
    return any(w in n for w in GOVERNMENT_WORDS)


def is_pharmacy_only(types: list[str], name: str = "") -> bool:
    """Medicine shops are not where you get treated (Google does not always tag them as pharmacies)."""
    if any(w in name.lower() for w in ("janaushadhi", "pharmacy", "chemist", "medical store", "medicals")):
        return True
    return any(t in types for t in ("pharmacy", "drugstore")) and not any(t in types for t in ("hospital", "doctor"))
CENTRE_QUERIES = ["primary health centre", "community health centre", "government hospital"]


def distance_m(lat1: float, lng1: float, lat2: float, lng2: float) -> int:
    """Great-circle distance in metres."""
    r = 6_371_000
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return int(2 * r * math.asin(math.sqrt(a)))


def _places_search(query: str, lat: float, lng: float, key: str) -> list[dict]:
    body = json.dumps({"textQuery": query, "maxResultCount": 10, "languageCode": "en",
                       "locationBias": {"circle": {"center": {"latitude": lat, "longitude": lng}, "radius": 25000.0}}})
    req = urllib.request.Request(PLACES_URL, data=body.encode(), method="POST", headers={
        "Content-Type": "application/json", "X-Goog-Api-Key": key, "X-Goog-FieldMask": PLACES_FIELDS})
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.load(resp).get("places", [])


@app.post("/nearby-centres")
def nearby_centres(lat: float = Form(...), lng: float = Form(...)):
    """Location comes in the body (not the URL) so it never lands in request logs."""
    if not (-90 <= lat <= 90 and -180 <= lng <= 180):
        raise HTTPException(status_code=400, detail="lat/lng out of range")
    key = os.environ.get("MAPS_API_KEY")
    if not key:
        raise HTTPException(status_code=503, detail="Maps not configured")  # the app falls back to Apple Maps
    with ThreadPoolExecutor(max_workers=len(CENTRE_QUERIES)) as pool:
        batches = list(pool.map(lambda q: _try_search(q, lat, lng, key), CENTRE_QUERIES))
    seen, centres = set(), []
    for place in (p for batch in batches for p in batch):
        loc = place.get("location") or {}
        if place.get("id") in seen or "latitude" not in loc or is_pharmacy_only(place.get("types", []), (place.get("displayName") or {}).get("text", "")):
            continue
        seen.add(place["id"])
        name = (place.get("displayName") or {}).get("text", "Health centre")
        centres.append({
            "name": name,
            "government": is_government(name),
            "address": place.get("formattedAddress", ""),
            "lat": loc["latitude"], "lng": loc["longitude"],
            "phone": place.get("nationalPhoneNumber"),
            "open_now": (place.get("currentOpeningHours") or {}).get("openNow"),
            "maps_url": place.get("googleMapsUri"),
            "rating": place.get("rating"),
            "distance_m": distance_m(lat, lng, loc["latitude"], loc["longitude"]),
        })
    if not centres and not any(batches):
        raise HTTPException(status_code=502, detail="Google Places unavailable")
    return {"centres": sorted(centres, key=lambda c: c["distance_m"])[:8], "source": "google-places"}


def _try_search(query: str, lat: float, lng: float, key: str) -> list[dict]:
    try:
        return _places_search(query, lat, lng, key)
    except Exception as e:  # one failing query should not hide the others
        print(f"Places search '{query}' failed: {e}")
        return []


# --- ASHA dashboard: a live list of alerts for the health worker, behind an access code ---

ASHA_CODE = os.environ.get("ASHA_CODE", "")
INDEX_PAGE = (Path(__file__).parent / "index.html").read_text(encoding="utf-8")
ASHA_PAGE = (Path(__file__).parent / "asha.html").read_text(encoding="utf-8")


def check_asha_code(code: str | None) -> None:
    if not ASHA_CODE or not code or not hmac.compare_digest(code.encode(), ASHA_CODE.encode()):
        raise HTTPException(status_code=401, detail="Wrong access code")


@app.get("/", response_class=HTMLResponse)
def home_page():
    return INDEX_PAGE


@app.get("/asha", response_class=HTMLResponse)
def asha_page():
    return ASHA_PAGE


@app.get("/alerts")
def list_alerts(x_asha_code: str | None = Header(None)):
    check_asha_code(x_asha_code)
    from google.cloud import firestore
    docs = alerts_db().collection("alerts").order_by("time", direction=firestore.Query.DESCENDING).limit(50).stream()
    alerts = []
    for d in docs:
        a = d.to_dict()
        alerts.append({"id": d.id, "household": a.get("household", ""), "symptoms": a.get("symptoms", ""),
                       "risk": a.get("risk", ""), "status": a.get("status", "new"),
                       "time": a["time"].isoformat() if a.get("time") else None})
    return {"alerts": alerts}


@app.post("/alerts/{alert_id}/visited")
def mark_visited(alert_id: str, x_asha_code: str | None = Header(None)):
    check_asha_code(x_asha_code)
    if not re.fullmatch(r"[A-Za-z0-9]{1,64}", alert_id):
        raise HTTPException(status_code=400, detail="bad alert id")
    alerts_db().collection("alerts").document(alert_id).update({"status": "visited", "visited_at": datetime.now(timezone.utc)})
    return {"ok": True}


# --- "Which medicine is this?": match a photo of a strip/box to the patient's prescription ---

IMAGE_TYPES = {"image/jpeg", "image/png", "image/heic", "image/webp"}
MIN_MATCH_CONFIDENCE = 0.75   # below this the app says "not sure, ask your pharmacist"


@app.post("/identify-medicine")
async def identify_medicine(image: UploadFile, medicines: str = Form(..., max_length=20000)):
    meds = parse_medicines(medicines)
    data = await image.read()
    mime = (image.content_type or "image/jpeg").lower()
    if not data or len(data) > 10_000_000 or mime not in IMAGE_TYPES:
        raise HTTPException(status_code=400, detail="send a JPEG/PNG photo up to 10 MB")
    criteria = {f"m{i}": " ".join(filter(None, [m["name"], m.get("dose", "")])) for i, m in enumerate(meds)}
    criteria["other"] = "None of these medicines, or no medicine name can be read in the photo."
    started = time.time()
    try:
        d = decisions_client.decisions.create(model="gemini-decision-1", input=[
            {"type": "image", "data": base64.b64encode(data).decode(), "mime_type": mime},
            {"type": "text", "text": "A patient's photo of a medicine strip, bottle or box."}],
            questions={"which": {"type": "choice", "criteria": criteria, "instructions":
                "Which of the patient's prescribed medicines is in this photo? Match the medicine name printed on "
                "the pack (a brand name counts if its generic medicine matches). If unsure, choose other."}})
    except errors.APIError as e:
        raise HTTPException(status_code=502, detail=f"Gemini error: {e.message}")
    a = d.answers["which"]
    index = int(a.choice[1:]) if a.choice.startswith("m") and a.confidence >= MIN_MATCH_CONFIDENCE else -1
    return {"index": index, "confidence": round(a.confidence, 3), "latency_ms": int((time.time() - started) * 1000)}
