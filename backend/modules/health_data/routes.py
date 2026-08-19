"""
Health Data Collection Module (Scope Document 6.2)
Users manually enter health readings (BP, heart rate, sugar, etc).
This is separate from /predict -- this is just raw logging/history,
useful for the dashboard even between prediction requests.
"""

import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from typing import Optional

from firebase_config import db
from config import COLLECTION_HEALTH_DATA
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/health-data", tags=["Health Data"])


class HealthDataIn(BaseModel):
    heart_rate: Optional[float] = Field(None, ge=30, le=250, description="beats per minute")
    ap_hi: Optional[float] = Field(None, ge=60, le=250, description="systolic BP")
    ap_lo: Optional[float] = Field(None, ge=30, le=200, description="diastolic BP")
    blood_sugar: Optional[float] = Field(None, ge=0, le=600, description="mg/dL")
    weight_kg: Optional[float] = Field(None, ge=20, le=300)
    note: Optional[str] = Field(None, max_length=300)


@router.post("")
def add_health_reading(reading: HealthDataIn, user: dict = Depends(get_current_user)):
    """Save one manual health reading entry for the logged-in user."""
    uid = user["uid"]

    doc_data = {
        **reading.model_dump(exclude_none=True),
        "uid": uid,
        "created_at": datetime.now(timezone.utc).isoformat(),
    }
    doc_ref = db.collection(COLLECTION_HEALTH_DATA).add(doc_data)

    logger.info("Health reading saved for uid=%s", uid)
    return {"message": "Health reading saved", "id": doc_ref[1].id}


@router.get("")
def list_health_readings(user: dict = Depends(get_current_user), limit: int = 20):
    """Return the user's most recent manual health readings."""
    uid = user["uid"]

    query = (
        db.collection(COLLECTION_HEALTH_DATA)
        .where("uid", "==", uid)
        .order_by("created_at", direction="DESCENDING")
        .limit(limit)
    )
    docs = query.stream()
    return [{"id": doc.id, **doc.to_dict()} for doc in docs]
