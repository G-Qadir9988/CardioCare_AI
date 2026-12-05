"""
Health data endpoints for authenticated users and the paired MAX30102 ESP32.

ESP32 readings are assigned to the account bound to the device in Firestore.
The patient UID is never supplied by the ESP32 or accepted from an app request.
"""

import hmac
import logging
import os
from datetime import datetime, timedelta, timezone
from typing import Optional
from uuid import uuid4

from fastapi import APIRouter, Depends, Header, HTTPException, Query
from firebase_admin import firestore
from pydantic import BaseModel, Field

from config import COLLECTION_HEALTH_DATA
from firebase_config import db
from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/health-data", tags=["Health Data"])

DEVICE_COLLECTION = "iot_devices"
PAIRING_COLLECTION = "iot_pairing_sessions"
PAIRING_WINDOW_SECONDS = 120


class HealthDataIn(BaseModel):
    heart_rate: Optional[float] = Field(None, ge=30, le=250, description="beats per minute")
    spo2_percent: Optional[float] = Field(
        None, ge=50, le=100, description="blood oxygen saturation percentage"
    )
    ap_hi: Optional[float] = Field(None, ge=60, le=250, description="systolic BP")
    ap_lo: Optional[float] = Field(None, ge=30, le=200, description="diastolic BP")
    blood_sugar: Optional[float] = Field(None, ge=0, le=600, description="mg/dL")
    weight_kg: Optional[float] = Field(None, ge=20, le=300)
    note: Optional[str] = Field(None, max_length=300)
    source: Optional[str] = Field(None, max_length=40)


class DeviceHealthDataIn(BaseModel):
    """Stable readings and the configured identity sent by the ESP32."""

    device_id: str = Field(..., min_length=4, max_length=64)
    heart_rate: int = Field(..., ge=30, le=250, description="beats per minute")
    spo2_percent: int = Field(..., ge=50, le=100)


class DevicePairingIn(BaseModel):
    device_id: str = Field(..., min_length=4, max_length=64)


def _device_config() -> tuple[str, str]:
    device_key = os.getenv("CARDIOCARE_IOT_DEVICE_KEY", "")
    device_id = os.getenv("CARDIOCARE_IOT_DEVICE_ID", "")
    if not device_key or not device_id:
        raise HTTPException(
            status_code=503,
            detail="IoT device is not configured. Set CARDIOCARE_IOT_DEVICE_KEY and CARDIOCARE_IOT_DEVICE_ID.",
        )
    return device_key, device_id


def _authenticate_device(device_key: str, supplied_device_id: str) -> str:
    expected_key, expected_device_id = _device_config()
    if not device_key or not hmac.compare_digest(device_key, expected_key):
        raise HTTPException(status_code=401, detail="Invalid IoT device key.")
    if not hmac.compare_digest(supplied_device_id, expected_device_id):
        raise HTTPException(status_code=403, detail="Unknown IoT device.")
    return expected_device_id


@router.post("")
def add_health_reading(reading: HealthDataIn, user: dict = Depends(get_current_user)):
    """Save one manual health reading for the signed-in user."""
    uid = user["uid"]
    doc_data = {
        **reading.model_dump(exclude_none=True),
        "uid": uid,
        "created_at": datetime.now(timezone.utc).isoformat(),
    }
    doc_ref = db.collection(COLLECTION_HEALTH_DATA).add(doc_data)
    logger.info("Health reading saved for uid=%s", uid)
    return {"message": "Health reading saved", "id": doc_ref[1].id}


@router.post("/device/pairing/start")
def start_device_pairing(user: dict = Depends(get_current_user)):
    """Start a short pairing request for this authenticated account.

    The user then presses BOOT on the running ESP32. Physical confirmation
    transfers the device's future readings to this account.
    """
    _, device_id = _device_config()
    uid = user["uid"]
    now = datetime.now(timezone.utc)
    expires_at = now + timedelta(seconds=PAIRING_WINDOW_SECONDS)
    session_id = uuid4().hex
    session_ref = db.collection(PAIRING_COLLECTION).document(device_id)

    @firestore.transactional
    def _create_session(transaction):
        # Transaction.get() in google-cloud-firestore yields snapshots, even
        # when the target is a single DocumentReference.
        existing = next(transaction.get(session_ref), None)
        if existing.exists:
            current = existing.to_dict() or {}
            current_expiry = current.get("expires_at")
            if (
                current.get("status") == "waiting"
                and current_expiry is not None
                and current_expiry > now
            ):
                raise HTTPException(
                    status_code=409,
                    detail="A pairing request is already active. Wait for it to finish or expire.",
                )

        transaction.set(
            session_ref,
            {
                "device_id": device_id,
                "uid": uid,
                "session_id": session_id,
                "status": "waiting",
                "created_at": now,
                "expires_at": expires_at,
            },
        )

    _create_session(db.transaction())
    logger.info("IoT pairing requested for uid=%s device=%s", uid, device_id)
    return {
        "device_id": device_id,
        "session_id": session_id,
        "status": "waiting",
        "expires_in_seconds": PAIRING_WINDOW_SECONDS,
    }


@router.get("/device/pairing/status")
def get_device_pairing_status(
    session_id: Optional[str] = Query(default=None, min_length=8, max_length=64),
    user: dict = Depends(get_current_user),
):
    """Return pairing state without revealing another account's UID."""
    _, device_id = _device_config()
    uid = user["uid"]
    device_ref = db.collection(DEVICE_COLLECTION).document(device_id)
    device_snapshot = device_ref.get()
    device_data = device_snapshot.to_dict() if device_snapshot.exists else {}
    if (device_data or {}).get("owner_uid") == uid:
        return {"paired": True, "status": "paired"}

    if session_id:
        session_snapshot = (
            db.collection(PAIRING_COLLECTION).document(device_id).get()
        )
        session = session_snapshot.to_dict() if session_snapshot.exists else {}
        if (session or {}).get("session_id") == session_id and (session or {}).get("uid") == uid:
            state = (session or {}).get("status", "waiting")
            expires_at = (session or {}).get("expires_at")
            if state == "waiting" and expires_at is not None:
                if expires_at <= datetime.now(timezone.utc):
                    state = "expired"
            if state == "paired":
                return {"paired": True, "status": "paired"}
            return {"paired": False, "status": state}

    return {"paired": False, "status": "not_paired"}


@router.post("/device/pairing/confirm")
def confirm_device_pairing(
    pairing: DevicePairingIn,
    device_key: str = Header(default="", alias="X-Device-Key"),
):
    """Confirm a pending app pairing after the physical BOOT-button press."""
    device_id = _authenticate_device(device_key, pairing.device_id)
    session_ref = db.collection(PAIRING_COLLECTION).document(device_id)
    device_ref = db.collection(DEVICE_COLLECTION).document(device_id)
    now = datetime.now(timezone.utc)

    @firestore.transactional
    def _confirm(transaction):
        session_snapshot = next(transaction.get(session_ref), None)
        session = session_snapshot.to_dict() if session_snapshot.exists else None
        if not session or session.get("status") != "waiting":
            raise HTTPException(
                status_code=409,
                detail="No active pairing request. Start pairing in the app first.",
            )
        expires_at = session.get("expires_at")
        if expires_at is None or expires_at <= now:
            raise HTTPException(status_code=410, detail="Pairing request expired.")

        owner_uid = session["uid"]
        transaction.set(
            device_ref,
            {
                "device_id": device_id,
                "owner_uid": owner_uid,
                "paired_at": now,
                "status": "paired",
            },
        )
        transaction.update(
            session_ref,
            {"status": "paired", "paired_at": now},
        )
        return owner_uid

    owner_uid = _confirm(db.transaction())
    logger.info("IoT device paired to uid=%s device=%s", owner_uid, device_id)
    return {"message": "Sensor paired successfully", "paired": True}


@router.delete("/device/pairing")
def unpair_device(user: dict = Depends(get_current_user)):
    """Disconnect the sensor from the current account."""
    _, device_id = _device_config()
    uid = user["uid"]
    device_ref = db.collection(DEVICE_COLLECTION).document(device_id)
    session_ref = db.collection(PAIRING_COLLECTION).document(device_id)

    @firestore.transactional
    def _unpair(transaction):
        device_snapshot = next(transaction.get(device_ref), None)
        session_snapshot = next(transaction.get(session_ref), None)
        device = device_snapshot.to_dict() if device_snapshot.exists else None
        if not device or device.get("owner_uid") != uid:
            raise HTTPException(status_code=404, detail="Sensor is not paired to this account.")

        transaction.delete(device_ref)
        session = session_snapshot.to_dict() if session_snapshot.exists else None
        if session and session.get("uid") == uid and session.get("status") == "waiting":
            transaction.delete(session_ref)

    _unpair(db.transaction())
    logger.info("IoT device unpaired from uid=%s device=%s", uid, device_id)
    return {"message": "Sensor disconnected", "paired": False}


@router.post("/device")
def add_device_health_reading(
    reading: DeviceHealthDataIn,
    device_key: str = Header(default="", alias="X-Device-Key"),
):
    """Save a device reading under the account currently paired to the device."""
    device_id = _authenticate_device(device_key, reading.device_id)
    device_ref = db.collection(DEVICE_COLLECTION).document(device_id)
    health_ref = db.collection(COLLECTION_HEALTH_DATA).document()
    now = datetime.now(timezone.utc)

    @firestore.transactional
    def _save_reading(transaction):
        device_snapshot = next(transaction.get(device_ref), None)
        device = device_snapshot.to_dict() if device_snapshot.exists else None
        owner_uid = (device or {}).get("owner_uid")
        if not owner_uid:
            raise HTTPException(
                status_code=409,
                detail="Sensor is not paired. Connect it from the app and press BOOT.",
            )

        transaction.set(
            health_ref,
            {
                "heart_rate": reading.heart_rate,
                "spo2_percent": reading.spo2_percent,
                "uid": owner_uid,
                "device_id": device_id,
                "source": "esp32_max30102",
                "created_at": now.isoformat(),
            },
        )
        transaction.update(device_ref, {"last_reading_at": now})
        return owner_uid

    owner_uid = _save_reading(db.transaction())
    logger.info("ESP32 health reading saved for uid=%s device=%s", owner_uid, device_id)
    return {"message": "Device reading saved", "id": health_ref.id}


@router.get("")
def list_health_readings(
    user: dict = Depends(get_current_user),
    limit: int = Query(default=20, ge=1, le=100),
):
    """Return only readings belonging to the authenticated user."""
    uid = user["uid"]
    query = (
        db.collection(COLLECTION_HEALTH_DATA)
        .where("uid", "==", uid)
        .order_by("created_at", direction="DESCENDING")
        .limit(limit)
    )
    docs = query.stream()
    return [{"id": doc.id, **doc.to_dict()} for doc in docs]
