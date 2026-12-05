"""
Report Extraction Module
POST /reports/extract : Accepts a medical report (PDF or image), asks Gemini to
read the values, and returns them in the format the Add Health Data form needs.

NOTHING is saved here and the uploaded file is never written to disk -- the
Flutter app shows the values to the user, who reviews them before saving.
"""

import os
import json
import logging
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from google import genai
from google.genai import types

from modules.auth.dependencies import get_current_user
from modules.chat.routes import GEMINI_MODEL

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/reports", tags=["Report Extraction"])

MAX_FILE_BYTES = 10 * 1024 * 1024  # 10 MB

MIME_BY_EXT = {
    ".pdf": "application/pdf",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
}
ALLOWED_MIMES = set(MIME_BY_EXT.values())

EXTRACTION_PROMPT = """You are a medical report reader. Read the attached report and extract ONLY
values that are explicitly printed in it. Never guess, estimate or calculate a value.
If something is not in the report, use null.

Return ONLY a JSON object with exactly these keys:
{
  "height_cm": number or null,
  "weight_kg": number or null,
  "ap_hi": number or null,            // systolic blood pressure, mmHg
  "ap_lo": number or null,            // diastolic blood pressure, mmHg
  "heart_rate": number or null,       // pulse, bpm
  "cholesterol_value": number or null,  // TOTAL cholesterol only (not LDL/HDL/triglycerides)
  "cholesterol_unit": "mg/dL" or "mmol/L" or null,
  "glucose_value": number or null,    // blood sugar / glucose
  "glucose_unit": "mg/dL" or "mmol/L" or null,
  "glucose_type": "fasting" or "random" or null,
  "report_date": string or null
}

Rules:
- Blood pressure like "130/85" means ap_hi=130, ap_lo=85.
- If height is given in feet/inches, convert to cm. If weight is in lb, convert to kg.
- Use the value and unit exactly as printed for cholesterol and glucose.
- If the file is not a medical report, return all keys as null."""


def _num(value):
    """Return float or None (Gemini sometimes returns strings like '130')."""
    try:
        if value is None or isinstance(value, bool):
            return None
        return float(value)
    except (TypeError, ValueError):
        return None


def _in_range(value, low, high):
    return value if value is not None and low <= value <= high else None


def _cholesterol_category(value, unit):
    """Total cholesterol -> 1 normal / 2 above normal / 3 well above normal."""
    if value is None:
        return None
    mgdl = value * 38.67 if unit == "mmol/L" else value
    if mgdl < 50 or mgdl > 700:  # implausible, probably misread
        return None
    if mgdl < 200:
        return 1
    if mgdl < 240:
        return 2
    return 3


def _glucose_category(value, unit, gtype):
    if value is None:
        return None
    mgdl = value * 18.016 if unit == "mmol/L" else value
    if mgdl < 30 or mgdl > 800:
        return None
    if gtype == "random":
        return 1 if mgdl < 140 else (2 if mgdl < 200 else 3)
    # fasting (also the default when the report does not say)
    return 1 if mgdl < 100 else (2 if mgdl < 126 else 3)


@router.post("/extract")
def extract_report(
    file: UploadFile = File(...),
    user: dict = Depends(get_current_user),
):
    uid = user.get("uid")
    if not uid:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "User authentication failed.")

    api_key = os.getenv("GEMINI_API_KEY")
    if not api_key:
        raise HTTPException(
            status.HTTP_500_INTERNAL_SERVER_ERROR,
            "Gemini API Key is not configured on the backend.",
        )

    # ---- Validate the upload ----
    ext = os.path.splitext(file.filename or "")[1].lower()
    mime = file.content_type if file.content_type in ALLOWED_MIMES else MIME_BY_EXT.get(ext)
    if mime is None:
        raise HTTPException(
            status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            "Unsupported file. Please upload a PDF, JPG, PNG or WEBP report.",
        )

    data = file.file.read(MAX_FILE_BYTES + 1)
    if len(data) > MAX_FILE_BYTES:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "File too large (max 10 MB).")
    if not data:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "The uploaded file is empty.")

    # ---- Ask Gemini to read the report ----
    try:
        client = genai.Client(api_key=api_key)
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=[
                types.Part.from_bytes(data=data, mime_type=mime),
                EXTRACTION_PROMPT,
            ],
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                temperature=0,
            ),
        )
        raw = json.loads(response.text or "{}")
        if not isinstance(raw, dict):
            raise ValueError("Gemini did not return a JSON object.")
    except Exception as e:
        logger.error("Report extraction failed for uid=%s: %s", uid, e, exc_info=True)
        raise HTTPException(
            status.HTTP_500_INTERNAL_SERVER_ERROR,
            "Could not read this report. Try a clearer photo or a PDF.",
        )

    # ---- Validate + convert (done in code, not by the AI) ----
    # Ranges match PatientRecord in modules/prediction/schemas.py
    fields = {
        "height_cm": _in_range(_num(raw.get("height_cm")), 100, 250),
        "weight_kg": _in_range(_num(raw.get("weight_kg")), 20, 300),
        "ap_hi": _in_range(_num(raw.get("ap_hi")), 60, 250),
        "ap_lo": _in_range(_num(raw.get("ap_lo")), 30, 200),
        "heart_rate": _in_range(_num(raw.get("heart_rate")), 40, 200),
        "cholesterol": _cholesterol_category(
            _num(raw.get("cholesterol_value")), raw.get("cholesterol_unit")
        ),
        "gluc": _glucose_category(
            _num(raw.get("glucose_value")), raw.get("glucose_unit"), raw.get("glucose_type")
        ),
    }

    # BP sanity: systolic must be higher than diastolic, else both are suspect
    if fields["ap_hi"] is not None and fields["ap_lo"] is not None:
        if fields["ap_hi"] <= fields["ap_lo"]:
            fields["ap_hi"] = fields["ap_lo"] = None

    # Keep tidy values (no 70.0000001)
    for k in ("height_cm", "weight_kg", "ap_hi", "ap_lo", "heart_rate"):
        if fields[k] is not None:
            fields[k] = round(fields[k], 1)

    found = [k for k, v in fields.items() if v is not None]
    missing = [k for k, v in fields.items() if v is None]

    logger.info("Report extracted for uid=%s | found=%s", uid, found)
    return {
        "status": "success",
        "fields": fields,
        "found": found,
        "missing": missing,
        "report_date": raw.get("report_date"),
    }
