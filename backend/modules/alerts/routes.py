"""
Alert & Notification Module (Scope Document 6.5)
Alerts are created automatically by the prediction module when a HIGH risk
result is detected (see modules/prediction/routes.py). This module lets the
frontend list them and mark them as seen.
"""

import logging
from fastapi import APIRouter, Depends, HTTPException

from firebase_config import db
from config import COLLECTION_ALERTS
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/alerts", tags=["Alerts"])


@router.get("")
def list_alerts(user: dict = Depends(get_current_user), unacknowledged_only: bool = False):
    uid = user["uid"]

    query = db.collection(COLLECTION_ALERTS).where("uid", "==", uid)
    if unacknowledged_only:
        query = query.where("acknowledged", "==", False)
    query = query.order_by("created_at", direction="DESCENDING")

    docs = query.stream()
    return [{"id": doc.id, **doc.to_dict()} for doc in docs]


@router.patch("/{alert_id}/acknowledge")
def acknowledge_alert(alert_id: str, user: dict = Depends(get_current_user)):
    uid = user["uid"]
    doc_ref = db.collection(COLLECTION_ALERTS).document(alert_id)
    doc = doc_ref.get()

    if not doc.exists or doc.to_dict().get("uid") != uid:
        raise HTTPException(status_code=404, detail="Alert not found.")

    doc_ref.update({"acknowledged": True})
    return {"message": "Alert acknowledged"}


@router.delete("/{alert_id}")
def dismiss_alert(alert_id: str, user: dict = Depends(get_current_user)):
    """
    Permanently dismisses an alert (used by the "Dismiss" button on the
    Alerts & Notifications screen). Unlike acknowledge, this removes the
    alert entirely so it won't reappear on the next screen load / refresh.
    """
    uid = user["uid"]
    doc_ref = db.collection(COLLECTION_ALERTS).document(alert_id)
    doc = doc_ref.get()

    if not doc.exists or doc.to_dict().get("uid") != uid:
        raise HTTPException(status_code=404, detail="Alert not found.")

    doc_ref.delete()
    return {"message": "Alert dismissed"}
