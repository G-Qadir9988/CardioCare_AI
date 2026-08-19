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

# ===== Risk thresholds (must match 09_Real_Life_Prediction.ipynb) =====
RISK_LOW_THRESHOLD = 0.33
RISK_MODERATE_THRESHOLD = 0.66

# ===== App settings =====
APP_NAME = "CardioCare AI Backend"
APP_VERSION = "1.0.0"

# CORS - allow frontend (Flutter app / local dev) to call this API
ALLOWED_ORIGINS = ["*"]  # tighten this before real deployment
