"""
Push Notification Service (Firebase Cloud Messaging)
Sends a real device push when a High CVD risk alert is created, so the
user is warned even if the app isn't open. Uses the same Firebase Admin
SDK already initialized in firebase_config.py -- FCM sends via the Admin
SDK are free on the Spark plan, no Cloud Functions or Blaze required.
"""

import logging
from typing import Optional
from firebase_admin import messaging

from firebase_config import db
from config import COLLECTION_USERS

logger = logging.getLogger("CardioCare_AI")


def _get_fcm_token(uid: str) -> Optional[str]:
    doc = db.collection(COLLECTION_USERS).document(uid).get()
    if not doc.exists:
        return None
    return doc.to_dict().get("fcm_token")


def send_user_push(uid: str, title: str, body: str, data: dict[str, str]) -> None:
    """Best-effort generic push used for appointment and consent updates."""
    token = _get_fcm_token(uid)
    if not token:
        return
    message = messaging.Message(
        notification=messaging.Notification(title=title, body=body),
        data={str(key): str(value) for key, value in data.items()},
        token=token,
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(channel_id="cardiocare_alerts"),
        ),
        apns=messaging.APNSConfig(payload=messaging.APNSPayload(aps=messaging.Aps(sound="default"))),
    )
    try:
        messaging.send(message)
    except messaging.UnregisteredError:
        db.collection(COLLECTION_USERS).document(uid).update({"fcm_token": None})
    except Exception as exc:
        logger.warning("Push notification failed for uid=%s: %s", uid, exc)


def send_high_risk_push(uid: str, cvd_probability: float) -> None:
    """
    Best-effort push notification for a High CVD risk result.
    Never raises -- a notification failure must never break the /predict
    response the user is actively waiting on (mirrors the non-blocking
    style already used for Firestore writes in prediction/routes.py).
    """
    token = _get_fcm_token(uid)
    if not token:
        logger.info("No FCM token on file for uid=%s -- skipping push", uid)
        return

    message = messaging.Message(
        notification=messaging.Notification(
            title="⚠️ High Cardiovascular Risk Detected",
            body=(
                f"Your latest assessment shows a {cvd_probability:.0%} risk "
                "probability. Tap to see details."
            ),
        ),
        data={
            "type": "HIGH_CVD_RISK",
            "screen": "/notifications",
        },
        token=token,
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(
                channel_id="cardiocare_alerts",
            ),
        ),
        apns=messaging.APNSConfig(
            payload=messaging.APNSPayload(
                aps=messaging.Aps(sound="default"),
            ),
        ),
    )

    try:
        response = messaging.send(message)
        logger.info("Push notification sent to uid=%s (message_id=%s)", uid, response)
    except messaging.UnregisteredError:
        # Token is stale (app uninstalled / token rotated) -- clean it up
        # so we stop trying to push to a dead device.
        logger.info("FCM token for uid=%s is unregistered; clearing it", uid)
        db.collection(COLLECTION_USERS).document(uid).update({"fcm_token": None})
    except Exception as e:
        logger.warning("Push notification failed for uid=%s: %s", uid, e)
