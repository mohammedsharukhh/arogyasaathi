import io
import os
import time
import wave
from typing import Literal

from fastapi import FastAPI, UploadFile, Form, HTTPException
from fastapi.responses import Response
from google import genai
from google.genai import types, errors
from pydantic import BaseModel

MODEL = os.environ.get("MODEL", "gemini-3.5-flash")
# If the main model is busy (503) or over quota (429), try these next.
FALLBACKS = [MODEL, "gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.6-flash",
             "gemini-3.5-flash-lite", "gemini-3.1-flash-lite"]
RETRY_ROUNDS = 2          # go through the whole list this many times
RETRY_WAIT_SECONDS = 4    # pause between rounds
TTS_MODELS = ["gemini-2.5-flash-preview-tts", "gemini-3.8-flash-tts", "gemini-3.1-flash-tts-preview"]

# v1beta is needed for speech (TTS) settings and the newest/preview models.
client = genai.Client(api_key=os.environ["GEMINI_API_KEY"],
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
            response_schema=Prescription),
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
