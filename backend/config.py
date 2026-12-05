"""
CardioCare AI - Backend Configuration
Central place for paths, constants, and environment settings.
"""

import os
from dotenv import load_dotenv

load_dotenv()

# ===== Paths =====
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PRODUCTION_DIR = os.path.join(BASE_DIR, "production")
MODEL_BUNDLE_PATH = os.path.join(PRODUCTION_DIR, "cardiocare_production_model.joblib")
FIREBASE_CREDENTIALS_PATH = os.path.join(BASE_DIR, "serviceAccountKey.json")

# ===== Firestore collection names =====
COLLECTION_USERS = "users"
COLLECTION_HEALTH_DATA = "health_data"
COLLECTION_PREDICTIONS = "predictions"
COLLECTION_ALERTS = "alerts"
COLLECTION_APPOINTMENTS = "appointments"
COLLECTION_APPOINTMENT_SLOTS = "appointment_slots"
COLLECTION_NOTIFICATIONS = "notifications"
COLLECTION_HISTORY_ACCESS = "history_access_requests"

# Appointment policy (local clinic time: Asia/Karachi).
APPOINTMENT_TIMEZONE = "Asia/Karachi"
APPOINTMENT_WORKDAYS = (0, 1, 2, 3, 4, 5)  # Monday through Saturday
APPOINTMENT_WINDOWS = ((10, 14), (16, 19))  # [start, end), 30-minute slots
APPOINTMENT_SLOT_MINUTES = 30
APPOINTMENT_BOOKING_DAYS = 14

# ===== Risk thresholds (must match 09_Real_Life_Prediction.ipynb) =====
RISK_LOW_THRESHOLD = 0.33
RISK_MODERATE_THRESHOLD = 0.66

# ===== App settings =====
APP_NAME = "CardioCare AI Backend"
APP_VERSION = "1.0.0"

# CORS - allow frontend (Flutter app / local dev) to call this API
ALLOWED_ORIGINS = ["*"]  # tighten this before real deployment
