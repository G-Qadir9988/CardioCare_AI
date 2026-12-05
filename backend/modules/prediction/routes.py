"""
Prediction Module - Routes
POST /predict : Runs the ML model on a patient record, saves the result
to Firestore strictly scoped under the authenticated user's UID, and returns the risk assessment.
"""

import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status

from firebase_config import db
from config import COLLECTION_PREDICTIONS, COLLECTION_ALERTS
from modules.auth.dependencies import get_current_user
from modules.prediction.schemas import PatientRecord, PredictionResult
from modules.prediction.model_loader import predictor, InputValidationError
from modules.alerts.push_service import send_high_risk_push

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/predict", tags=["Prediction"])


@router.post("", response_model=PredictionResult)
def predict_risk(record: PatientRecord, user: dict = Depends(get_current_user)):
    """
    Evaluates health parameters, generates CVD risk score, logs results to
    Firestore under user's UID, and triggers automatic alerts for high-risk cases.
    """
    uid = user.get("uid")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user UID not found."
        )

    # 1. Run inference using the trained ML model
    try:
        input_data = record.model_dump()
        result = predictor.predict(input_data)
    except InputValidationError as e:
        logger.warning("Input validation error for uid=%s: %s", uid, e)
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, 
            detail=str(e)
        )
    except Exception as e:
        logger.error("Prediction model inference failed for uid=%s: %s", uid, e, exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, 
            detail="Prediction processing failed. Please verify your inputs and try again."
        )

    iso_now = datetime.now(timezone.utc).isoformat()

    # 2. Persist prediction to Firestore (Scoped strictly to uid)
    try:
        doc_data = {
            **result,
            "inputs": input_data,       # Used by Flutter History screen
            "input": input_data,        # Backward compatibility alias
            "uid": uid,
            "user_id": uid,             # Redundant alias for multi-service support
            "created_at": iso_now,
        }
        prediction_ref, _ = db.collection(COLLECTION_PREDICTIONS).add(doc_data)
        result["prediction_id"] = prediction_ref.id
        logger.info("Prediction successfully saved to Firestore for uid=%s", uid)
    except Exception as ex:
        # Non-blocking log to ensure user still receives their immediate prediction result
        logger.warning("Firestore save skipped for uid=%s: %s", uid, ex)

    # 3. Trigger alert if risk band is High (Module 6.5)
    if result.get("risk_band") == "High":
        cvd_prob = result.get("cvd_probability", 0.0)
        try:
            alert_doc = {
                "uid": uid,
                "user_id": uid,
                "type": "HIGH_CVD_RISK",
                "message": f"High cardiovascular risk detected (probability: {cvd_prob:.0%}).",
                "cvd_probability": cvd_prob,
                "created_at": iso_now,
                "acknowledged": False,
            }
            db.collection(COLLECTION_ALERTS).add(alert_doc)
            logger.info("High CVD risk alert logged for uid=%s", uid)
        except Exception as alert_ex:
            logger.warning("Alert creation skipped for uid=%s: %s", uid, alert_ex)

        # 4. Push a real device notification (FCM) so the user is warned
        #    even if the app isn't open. Best-effort -- never raises.
        send_high_risk_push(uid, cvd_prob)

    logger.info("Prediction completed for uid=%s -> Risk: %s", uid, result.get("risk_band"))
    return result
