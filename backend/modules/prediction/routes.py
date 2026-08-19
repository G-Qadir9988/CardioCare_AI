"""
Prediction Module - Routes
POST /predict : Runs the ML model on a patient record, saves the result
to Firestore under that user, and returns the risk assessment.

This is Module 6.4 (Health Risk Prediction) from the Scope Document.
"""

import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException

from firebase_config import db
from config import COLLECTION_PREDICTIONS, COLLECTION_ALERTS
from modules.auth.dependencies import get_current_user
from modules.prediction.schemas import PatientRecord, PredictionResult
from modules.prediction.model_loader import predictor, InputValidationError

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/predict", tags=["Prediction"])


@router.post("", response_model=PredictionResult)
def predict_risk(record: PatientRecord, user: dict = Depends(get_current_user)):
    uid = user["uid"]

    try:
        # Run inference using the trained machine learning predictor
        result = predictor.predict(record.model_dump())
    except InputValidationError as e:
        raise HTTPException(status_code=422, detail=str(e))
    except Exception as e:
        logger.error("Prediction failed for uid=%s: %s", uid, e)
        raise HTTPException(status_code=500, detail="Prediction failed. Please try again.")

    # Save this prediction to Firestore (Feeds Module 6.8: Patient History)
    try:
        doc_data = {
            **result,
            "input": record.model_dump(),
            "uid": uid,
            "created_at": datetime.now(timezone.utc).isoformat(),
        }
        db.collection(COLLECTION_PREDICTIONS).add(doc_data)
    except Exception as ex:
        # Prevents breaking the API response if Firestore local testing fails
        logger.warning("Firestore save skipped: %s", ex)

    # If risk band is High, automatically raise an alert (Feeds Module 6.5: Alerts)
    if result.get("risk_band") == "High":
        try:
            db.collection(COLLECTION_ALERTS).add({
                "uid": uid,
                "type": "HIGH_CVD_RISK",
                "message": f"High cardiovascular risk detected (probability: {result.get('cvd_probability', 0):.0%}).",
                "cvd_probability": result.get("cvd_probability"),
                "created_at": datetime.now(timezone.utc).isoformat(),
                "acknowledged": False,
            })
            logger.info("High risk alert raised for uid=%s", uid)
        except Exception as alert_ex:
            logger.warning("Alert creation skipped: %s", alert_ex)

    logger.info("Prediction complete for uid=%s -> %s", uid, result.get("risk_band"))
    return result