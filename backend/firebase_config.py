"""
CardioCare AI - Firebase Admin SDK Setup
Initializes Firebase once. Every module imports `db` and `auth` from here.
"""

import os
import logging
import firebase_admin
from firebase_admin import credentials, firestore, auth as firebase_auth

from config import FIREBASE_CREDENTIALS_PATH

logger = logging.getLogger("CardioCare_AI")

if not firebase_admin._apps:
    if not os.path.exists(FIREBASE_CREDENTIALS_PATH):
        raise FileNotFoundError(
            f"Firebase service account key not found at {FIREBASE_CREDENTIALS_PATH}. "
            "Download it from Firebase Console > Project Settings > Service Accounts "
            "and save it as 'serviceAccountKey.json' in the backend/ folder."
        )
    cred = credentials.Certificate(FIREBASE_CREDENTIALS_PATH)
    firebase_admin.initialize_app(cred)
    logger.info("Firebase Admin SDK initialized")

# Shared handles used across the app
db = firestore.client()
auth = firebase_auth
