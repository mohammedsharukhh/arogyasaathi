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
