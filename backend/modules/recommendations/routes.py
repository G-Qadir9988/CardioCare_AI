"""
Recommendation System Module - Routes
GET  /recommendations : Builds personalized diet/exercise/lifestyle
                         recommendations from the user's most recent
                         prediction stored in Firestore.
POST /recommendations : Same, but built directly from a record + risk_band
                         passed in the request body (e.g. right after
                         calling /predict, without a second Firestore read).
"""

import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from google.cloud import firestore

from firebase_config import db
from config import COLLECTION_PREDICTIONS
from modules.auth.dependencies import get_current_user
from modules.recommendations.engine import generate_recommendations
from modules.recommendations.schemas import RecommendationRequest, RecommendationResult

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/recommendations", tags=["Recommendations"])


@router.get("", response_model=RecommendationResult)
def get_recommendations(user: dict = Depends(get_current_user)):
    """
    Fetches the authenticated user's latest saved prediction from Firestore
    and generates personalized recommendations from it.
    """
    uid = user.get("uid")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user UID not found.",
        )

    try:
        query = (
            db.collection(COLLECTION_PREDICTIONS)
            .where("uid", "==", uid)
            .order_by("created_at", direction=firestore.Query.DESCENDING)
            .limit(1)
        )
        docs = list(query.stream())
    except Exception as e:
        logger.warning("Ordered latest-prediction query failed, falling back: %s", e)
        docs = []
        try:
            fallback = list(
                db.collection(COLLECTION_PREDICTIONS).where("uid", "==", uid).stream()
            )
            fallback.sort(key=lambda d: str((d.to_dict() or {}).get("created_at", "")), reverse=True)
            docs = fallback[:1]
        except Exception as inner_e:
            logger.error("Fallback latest-prediction query failed for uid=%s: %s", uid, inner_e)

    if not docs:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No prediction history found yet. Run a prediction first to get personalized recommendations.",
        )

    data = docs[0].to_dict() or {}
    risk_band = data.get("risk_band", "Moderate")
    record = data.get("inputs") or data.get("input") or {}

    result = generate_recommendations(record, risk_band)
    result["source"] = "latest_prediction"
    result["generated_at"] = datetime.now(timezone.utc).isoformat()
    return result


@router.post("", response_model=RecommendationResult)
def post_recommendations(
    payload: RecommendationRequest, user: dict = Depends(get_current_user)
):
    """
    Generates recommendations directly from a record + risk_band supplied
    by the client -- useful right after a /predict call to avoid a second
    Firestore round trip.
    """
    result = generate_recommendations(payload.record.model_dump(), payload.risk_band)
    result["source"] = "provided"
    result["generated_at"] = datetime.now(timezone.utc).isoformat()
    return result
