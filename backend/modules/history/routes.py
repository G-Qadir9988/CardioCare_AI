"""
Patient History & Visualization Module
Feeds data to the Flutter frontend dashboard and history screens.
Ensures strict user scoping against the verified Firebase Auth UID.
"""

import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, status
from google.cloud import firestore

from firebase_config import db
from config import COLLECTION_PREDICTIONS, COLLECTION_HEALTH_DATA
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/history", tags=["Patient History"])


def _serialize_doc(doc) -> dict:
    """Helper to convert Firestore document to a JSON-safe dictionary."""
    data = doc.to_dict() or {}
    data["id"] = doc.id
    
    # Format datetime/timestamps to ISO 8601 string for Flutter UI
    if "created_at" in data and hasattr(data["created_at"], "isoformat"):
        data["created_at"] = data["created_at"].isoformat()
    elif "timestamp" in data and hasattr(data["timestamp"], "isoformat"):
        data["timestamp"] = data["timestamp"].isoformat()
        
    return data


@router.get("")
@router.get("/predictions")
def get_prediction_history(
    user: dict = Depends(get_current_user),
    limit: int = 50
):
    """
    Returns the authenticated user's past predictions, sorted newest first.
    Strictly filtered by uid to prevent cross-user data leakage.
    """
    uid = user.get("uid")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user UID not found."
        )

    try:
        # 1. Attempt ordered query (requires composite index if combined with filters)
        query = (
            db.collection(COLLECTION_PREDICTIONS)
            .where("uid", "==", uid)
            .order_by("created_at", direction=firestore.Query.DESCENDING)
            .limit(limit)
        )
        records = [_serialize_doc(doc) for doc in query.stream()]
        return {"status": "success", "count": len(records), "records": records}

    except Exception as e:
        logger.warning("Ordered query failed (possibly missing index), falling back to client-side sort: %s", e)
        
        # 2. Resilient fallback query: filter by uid and sort in Python memory
        try:
            fallback_query = (
                db.collection(COLLECTION_PREDICTIONS)
                .where("uid", "==", uid)
                .limit(limit)
            )
            records = [_serialize_doc(doc) for doc in fallback_query.stream()]
            records.sort(key=lambda x: str(x.get("created_at", "")), reverse=True)
            return {"status": "success", "count": len(records), "records": records}
            
        except Exception as inner_e:
            logger.error("Failed to fetch prediction history for user %s: %s", uid, inner_e)
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to fetch health history: {str(inner_e)}"
            )


@router.get("/summary")
def get_health_summary(user: dict = Depends(get_current_user)):
    """
    Quick summary card endpoint: returns latest risk level and total prediction counts.
    """
    uid = user.get("uid")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user UID not found."
        )

    try:
        # Fetch all prediction records for the user to compute summary
        query = (
            db.collection(COLLECTION_PREDICTIONS)
            .where("uid", "==", uid)
        )
        docs = list(query.stream())

        if not docs:
            return {
                "status": "success",
                "has_data": False,
                "total_predictions": 0,
                "latest_risk_band": None,
                "latest_cvd_probability": None,
                "latest_date": None
            }

        records = [_serialize_doc(doc) for doc in docs]
        records.sort(key=lambda x: str(x.get("created_at", "")), reverse=True)
        latest = records[0]

        return {
            "status": "success",
            "has_data": True,
            "total_predictions": len(records),
            "latest_risk_band": latest.get("risk_band"),
            "latest_cvd_probability": latest.get("cvd_probability"),
            "latest_date": latest.get("created_at"),
            "latest_inputs": latest.get("inputs", {})
        }

    except Exception as e:
        logger.error("Failed to fetch health summary for user %s: %s", uid, e)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to fetch health summary: {str(e)}"
        )