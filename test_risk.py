"""Run: python test_risk.py  (safety rules of the red-flag check)"""
from main import risk_level

assert risk_level("home_care", 0.95, 0.05, keyword_hit=True) == "high"      # keywords always win
assert risk_level("call_108", 0.99, 0.99, keyword_hit=False) == "high"
assert risk_level("home_care", 0.95, 0.9, keyword_hit=False) == "high"      # model says danger
assert risk_level("home_care", 0.60, 0.05, keyword_hit=False) == "medium"   # unsure -> ASHA, never low
assert risk_level(None, 0.0, 0.0, keyword_hit=False) == "medium"            # Decisions API down -> ASHA
assert risk_level("other", 0.99, 0.0, keyword_hit=False) == "medium"
assert risk_level("home_care", 0.95, 0.05, keyword_hit=False) == "low"
print("risk rules ok")

from main import distance_m
assert distance_m(12.9716, 77.5946, 12.9716, 77.5946) == 0
assert 280_000 < distance_m(12.9716, 77.5946, 13.0827, 80.2707) < 300_000   # Bengaluru to Chennai ~290 km
print("distance ok")

from main import is_government, is_pharmacy_only
assert is_government("Primary Health Centre, Marathahalli") and is_government("Government District Hospital")
assert not is_government("Afiya Hospital")
assert is_pharmacy_only([], "Pradhan Mantri Bharatiya Janaushadhi Kendra") and is_pharmacy_only(["pharmacy", "store"]) and not is_pharmacy_only(["hospital", "pharmacy"])
print("places filters ok")

from main import tts_input
assert tts_input("  ನಮಸ್ಕಾರ  ") == "ನಮಸ್ಕಾರ"   # nothing added: TTS reads added instructions aloud
print("tts input ok")
