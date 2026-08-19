"""
Patient History & Visualization Module (Scope Document 6.8)
Feeds data to the frontend dashboard for graphs/trends.
Abdul Raffay's frontend will call these endpoints to draw charts.
"""

import logging
from fastapi import APIRouter, Depends

from firebase_config import db
from config import COLLECTION_PREDICTIONS
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/history", tags=["Patient History"])


@router.get("/predictions")
def get_prediction_history(user: dict = Depends(get_current_user), limit: int = 50):
    """Returns the user's past predictions, most recent first -- for trend graphs."""
    uid = user["uid"]

    query = (
        db.collection(COLLECTION_PREDICTIONS)
        .where("uid", "==", uid)
        .order_by("created_at", direction="DESCENDING")
        .limit(limit)
    )
    docs = query.stream()
    return [{"id": doc.id, **doc.to_dict()} for doc in docs]


@router.get("/summary")
def get_health_summary(user: dict = Depends(get_current_user)):
    """Quick summary card: latest risk level + how many predictions total."""
    uid = user["uid"]

    query = (
        db.collection(COLLECTION_PREDICTIONS)
        .where("uid", "==", uid)
        .order_by("created_at", direction="DESCENDING")
        .limit(1)
    )
    docs = list(query.stream())

    if not docs:
        return {"has_data": False}

    latest = docs[0].to_dict()
    return {
        "has_data": True,
        "latest_risk_band": latest.get("risk_band"),
        "latest_cvd_probability": latest.get("cvd_probability"),
        "latest_date": latest.get("created_at"),
    }
