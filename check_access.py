"""Which Gemini models does this key reach? Run: python check_access.py
OK = usable. 429 with "limit: 0" = no access yet, show a mentor. 404 = wrong model id."""
import os

from google import genai
from google.genai import errors

MODELS = ["gemini-4-neon", "gemini-4-hydrogen", "gemini-4-carbon", "gemini-4-argon",
          "gemini-3.8-flash", "gemini-3.5-flash"]

client = genai.Client(api_key=os.environ["GEMINI_API_KEY"])
beta = genai.Client(api_key=os.environ["GEMINI_API_KEY"], http_options={"api_version": "v1beta"})


def check(name, call):
    try:
        call()
        print(f"OK    {name}")
        return True
    except errors.APIError as e:
        print(f"{e.code}   {name}: {(e.message or '')[:90]}")
        return False


results = [check(m, lambda m=m: client.models.generate_content(model=m, contents="Say hello in Kannada"))
           for m in MODELS]
results.append(check("gemini-decision-1 (Decisions API)", lambda: beta.decisions.create(
    model="gemini-decision-1",
    input=[{"type": "text", "text": "The patient says: chest pain and sweating."}],
    questions={"red_flag": {"type": "noul", "instructions": "Is this a danger sign that needs a health worker today?"}},
)))
print(f"\n{sum(results)}/{len(results)} reachable")
