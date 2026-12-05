from fastapi import APIRouter, Depends, HTTPException
from datetime import datetime, timezone

from config import COLLECTION_NOTIFICATIONS
from firebase_config import db
from modules.auth.dependencies import get_current_user

router = APIRouter(prefix="/notifications", tags=["Notifications"])


@router.get("")
def list_notifications(user: dict = Depends(get_current_user)):
    uid = user.get("uid")
    if not uid:
        raise HTTPException(status_code=401, detail="Authenticated UID is missing.")
    docs = db.collection(COLLECTION_NOTIFICATIONS).where("userId", "==", uid).stream()
    rows = [{"id": doc.id, **(doc.to_dict() or {})} for doc in docs]
    rows.sort(key=lambda row: str(row.get("createdAt", "")), reverse=True)
    return rows[:100]


@router.patch("/{notification_id}/read")
def mark_notification_read(notification_id: str, user: dict = Depends(get_current_user)):
    uid = user.get("uid")
    ref = db.collection(COLLECTION_NOTIFICATIONS).document(notification_id)
    snap = ref.get()
    if not snap.exists or (snap.to_dict() or {}).get("userId") != uid:
        raise HTTPException(status_code=404, detail="Notification not found.")
    ref.update({"read": True, "readAt": datetime.now(timezone.utc).isoformat()})
    return {"message": "Notification marked as read."}
