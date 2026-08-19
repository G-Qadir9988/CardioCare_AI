"""
Auth Module - Routes
NOTE: Actual sign-up/sign-in (email+password) happens on the Flutter app
directly via the Firebase Auth SDK -- that's how Firebase Auth is designed
to work, the backend never touches passwords. This backend only:
  1. Verifies the token Flutter sends us (see dependencies.py)
  2. Creates/reads the user's PROFILE document in Firestore
     (name, age, gender, etc -- things Firebase Auth doesn't store)
"""

import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from firebase_config import db
from config import COLLECTION_USERS
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/auth", tags=["Authentication"])


class UserProfileIn(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=100)
    age: int = Field(..., ge=1, le=120)
    gender: int = Field(..., description="1=female, 2=male (matches dataset convention)")


@router.post("/profile")
def create_or_update_profile(profile: UserProfileIn, user: dict = Depends(get_current_user)):
    """Called once after the Flutter app signs the user up, to save extra profile info."""
    uid = user["uid"]
    doc_ref = db.collection(COLLECTION_USERS).document(uid)

    doc_ref.set({
        "uid": uid,
        "email": user.get("email"),
        "full_name": profile.full_name,
        "age": profile.age,
        "gender": profile.gender,
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }, merge=True)

    logger.info("Profile saved for uid=%s", uid)
    return {"message": "Profile saved successfully", "uid": uid}


@router.get("/profile")
def get_profile(user: dict = Depends(get_current_user)):
    """Returns the logged-in user's profile."""
    uid = user["uid"]
    doc = db.collection(COLLECTION_USERS).document(uid).get()

    if not doc.exists:
        raise HTTPException(status_code=404, detail="Profile not found. Create one first via POST /auth/profile.")

    return doc.to_dict()
