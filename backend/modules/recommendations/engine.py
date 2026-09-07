"""
Recommendation System Module - Rules Engine
Takes the same raw inputs used by the CVD prediction model, plus the
risk_band already produced by /predict, and generates a personalized,
explainable set of diet / exercise / lifestyle recommendations.

Deliberately NOT another ML model: this is a deterministic, auditable
rules engine layered on top of clinical thresholds (WHO / AHA-style
cutoffs for blood pressure, cholesterol, glucose, BMI). That makes the
"why" behind every suggestion traceable, which is important for a
health-adjacent FYP module.
"""

from typing import Any, Dict, List


# ---------------------------------------------------------------------------
# Static content library, grouped by risk tier.
# Each tier has a base set of diet / exercise / lifestyle items that always
# apply, plus a bank of conditional "flag" items appended based on the
# user's actual entered values (see _collect_flags below).
# ---------------------------------------------------------------------------

_BASE_CONTENT: Dict[str, Dict[str, List[str]]] = {
    "Low": {
        "diet": [
            "Keep following a balanced diet rich in fruits, vegetables, and whole grains",
            "Limit red and processed meat to a few times a week",
            "Favor healthy fats such as olive oil, nuts, and fish over saturated fats",
        ],
        "exercise": [
            "Maintain at least 150 minutes of moderate aerobic activity per week",
            "Include 2 days of light strength training for overall fitness",
            "Stay active with walking, cycling, or swimming you enjoy",
        ],
        "lifestyle": [
            "Continue routine annual health checkups",
            "Keep a consistent sleep schedule of 7-8 hours",
            "Practice stress management such as mindfulness or hobbies",
        ],
    },
    "Moderate": {
        "diet": [
            "Reduce sodium intake to under 5g/day; avoid adding extra salt",
            "Increase fiber intake through vegetables, legumes, and whole grains",
            "Limit sugary drinks and refined carbohydrates",
        ],
        "exercise": [
            "Aim for 30 minutes of brisk walking or moderate cardio, 5 days a week",
            "Add light resistance training twice a week",
            "Avoid long sedentary periods -- stand or move every hour",
        ],
        "lifestyle": [
            "Monitor blood pressure at home weekly",
            "Schedule a checkup with a physician within the next 1-3 months",
            "Reduce stress through regular sleep and relaxation techniques",
        ],
    },
    "High": {
        "diet": [
            "Adopt a strict low-sodium diet, under 2g/day",
            "Minimize saturated fat, fried food, and processed snacks",
            "Prioritize a heart-healthy eating pattern (e.g. DASH or Mediterranean style)",
        ],
        "exercise": [
            "Start with light, doctor-approved activity such as short daily walks",
            "Avoid strenuous or high-intensity exercise until cleared by a physician",
            "Gradually build activity levels only under medical supervision",
        ],
        "lifestyle": [
            "Seek medical consultation as soon as possible",
            "Track blood pressure daily and log readings",
            "Prioritize 7-8 hours of sleep and minimize stress triggers",
        ],
    },
}

# Conditional overlays keyed by flag name. Each maps to the extra
# diet / exercise / lifestyle items appended when that flag is triggered.
_FLAG_CONTENT: Dict[str, Dict[str, List[str]]] = {
    "hypertension": {
        "diet": ["Cut back on salty and packaged foods; check nutrition labels for sodium"],
        "exercise": ["Favor low-impact cardio (walking, swimming) over high-intensity training"],
        "lifestyle": ["Track blood pressure at home and share the log with your doctor"],
    },
    "high_cholesterol": {
        "diet": ["Reduce fried and fatty foods; add oats, nuts, and fatty fish for healthy cholesterol"],
        "exercise": ["Regular aerobic activity helps raise HDL (\"good\") cholesterol"],
        "lifestyle": ["Consider a lipid panel re-check with your doctor in the coming months"],
    },
    "high_glucose": {
        "diet": ["Limit refined sugar and simple carbohydrates; favor low-glycemic foods"],
        "exercise": ["Post-meal light walks (10-15 min) help regulate blood sugar"],
        "lifestyle": ["Monitor blood glucose periodically and discuss with a physician"],
    },
    "smoking": {
        "diet": ["Add antioxidant-rich foods (berries, leafy greens) to help offset oxidative stress"],
        "exercise": ["Light cardio can help manage nicotine cravings and improve lung capacity"],
        "lifestyle": ["Consider a structured smoking-cessation program or nicotine replacement therapy"],
    },
    "alcohol": {
        "diet": ["Stay well hydrated and limit alcohol to occasional, moderate amounts"],
        "exercise": [],
        "lifestyle": ["Consider reducing alcohol intake; it directly affects blood pressure and heart rhythm"],
    },
    "inactive": {
        "diet": [],
        "exercise": ["Start small: 10-minute walks, gradually building toward 150 min/week"],
        "lifestyle": ["Set a simple daily movement goal to build a consistent habit"],
    },
    "obesity": {
        "diet": ["Focus on a modest calorie deficit with nutrient-dense whole foods"],
        "exercise": ["Combine cardio with strength training to support healthy weight loss"],
        "lifestyle": ["Track weight weekly (not daily) to monitor gradual, sustainable progress"],
    },
    "overweight": {
        "diet": ["Watch portion sizes and reduce calorie-dense processed foods"],
        "exercise": ["Aim to gradually increase weekly activity to support a healthy weight"],
        "lifestyle": [],
    },
}

_FLAG_LABELS = {
    "hypertension": "High Blood Pressure",
    "high_cholesterol": "High Cholesterol",
    "high_glucose": "High Blood Glucose",
    "smoking": "Smoking",
    "alcohol": "Alcohol Consumption",
    "inactive": "Physical Inactivity",
    "obesity": "Obesity (BMI \u2265 30)",
    "overweight": "Overweight (BMI 25-29.9)",
}

_CHECKUP_FREQUENCY = {
    "Low": "Annually",
    "Moderate": "Every 1-3 months",
    "High": "As soon as possible",
}

_SUMMARY = {
    "Low": "Your cardiovascular risk is low. Keep up your healthy habits to stay that way.",
    "Moderate": "Your cardiovascular risk is moderate. A few targeted lifestyle changes can bring it down.",
    "High": "Your cardiovascular risk is high. Please prioritize medical consultation alongside these changes.",
}


def _collect_flags(record: Dict[str, Any]) -> List[str]:
    """Inspects raw patient inputs and returns the list of triggered flags."""
    flags: List[str] = []

    ap_hi = record.get("ap_hi", 120)
    ap_lo = record.get("ap_lo", 80)
    if ap_hi >= 140 or ap_lo >= 90:
        flags.append("hypertension")

    if record.get("cholesterol", 1) >= 2:
        flags.append("high_cholesterol")

    if record.get("gluc", 1) >= 2:
        flags.append("high_glucose")

    if record.get("smoke", 0) == 1:
        flags.append("smoking")

    if record.get("alco", 0) == 1:
        flags.append("alcohol")

    if record.get("active", 1) == 0:
        flags.append("inactive")

    height_cm = record.get("height_cm")
    weight_kg = record.get("weight_kg")
    if height_cm and weight_kg:
        bmi = weight_kg / ((height_cm / 100) ** 2)
        if bmi >= 30:
            flags.append("obesity")
        elif bmi >= 25:
            flags.append("overweight")

    return flags


def _dedupe(items: List[str], max_items: int = 5) -> List[str]:
    """De-duplicates while preserving order, then caps the list length so
    cards stay readable (base items always win the slots first)."""
    seen = set()
    result = []
    for item in items:
        if item and item not in seen:
            seen.add(item)
            result.append(item)
    return result[:max_items]


def generate_recommendations(record: Dict[str, Any], risk_band: str) -> Dict[str, Any]:
    """
    Builds a personalized recommendation payload.

    record: raw patient input dict (same shape as PatientRecord.model_dump()
            or Firestore's stored `inputs` field).
    risk_band: "Low" | "Moderate" | "High" (from the prediction module).
    """
    risk_band = risk_band if risk_band in _BASE_CONTENT else "Moderate"
    base = _BASE_CONTENT[risk_band]

    diet = list(base["diet"])
    exercise = list(base["exercise"])
    lifestyle = list(base["lifestyle"])

    flags = _collect_flags(record)
    for flag in flags:
        overlay = _FLAG_CONTENT.get(flag, {})
        diet.extend(overlay.get("diet", []))
        exercise.extend(overlay.get("exercise", []))
        lifestyle.extend(overlay.get("lifestyle", []))

    return {
        "risk_band": risk_band,
        "summary": _SUMMARY[risk_band],
        "checkup_frequency": _CHECKUP_FREQUENCY[risk_band],
        "diet": _dedupe(diet),
        "exercise": _dedupe(exercise),
        "lifestyle": _dedupe(lifestyle),
        "priority_flags": [_FLAG_LABELS[f] for f in flags],
    }
