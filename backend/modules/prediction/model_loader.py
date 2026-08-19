"""
Prediction Module - Model Loader
Loads cardiocare_production_model.joblib ONCE when the server starts
(not on every request -- that would be slow). Mirrors the loading logic
from 09_Real_Life_Prediction.ipynb cell 2.
"""

import os
import logging
import joblib
import pandas as pd

from config import MODEL_BUNDLE_PATH, RISK_LOW_THRESHOLD, RISK_MODERATE_THRESHOLD

logger = logging.getLogger("CardioCare_AI")


class InputValidationError(ValueError):
    pass


class CVDPredictor:
    """Wraps the trained Random Forest bundle + scaler + feature order."""

    def __init__(self, bundle_path: str = MODEL_BUNDLE_PATH):
        if not os.path.exists(bundle_path):
            raise FileNotFoundError(
                f"Production model not found at {bundle_path}. "
                "Make sure cardiocare_production_model.joblib is in backend/production/."
            )

        bundle = joblib.load(bundle_path)
        self.model = bundle["model"]
        self.scaler = bundle["scaler"]
        self.feature_names = bundle["feature_names"]
        self.model_card = bundle["model_card"]

        logger.info(
            "Loaded production model '%s' | selected by %s=%.3f",
            self.model_card["model_name"],
            self.model_card["selection_metric"],
            self.model_card["metrics_on_test_set"][self.model_card["selection_metric"]],
        )

    def _engineer_features(self, record: dict) -> pd.DataFrame:
        """Mirrors engineer_features() from 09_Real_Life_Prediction.ipynb exactly."""
        bmi = record["weight_kg"] / ((record["height_cm"] / 100) ** 2)
        row = {
            "age": record["age_years"],
            "gender": record["gender"],
            "height": record["height_cm"],
            "weight": record["weight_kg"],
            "ap_hi": record["ap_hi"],
            "ap_lo": record["ap_lo"],
            "cholesterol": record["cholesterol"],
            "gluc": record["gluc"],
            "smoke": record["smoke"],
            "alco": record["alco"],
            "active": record["active"],
            "bmi": bmi,
        }
        return pd.DataFrame([row])[self.feature_names]  # enforce training column order

    def predict(self, record: dict) -> dict:
        """Takes one raw patient record (dict) and returns a risk assessment."""
        raw_df = self._engineer_features(record)
        scaled = self.scaler.transform(raw_df)

        if hasattr(self.model, "predict_proba"):
            proba = self.model.predict_proba(scaled)[:, 1][0]
        else:
            proba = float(self.model.predict(scaled)[0])

        if proba < RISK_LOW_THRESHOLD:
            risk_band = "Low"
        elif proba < RISK_MODERATE_THRESHOLD:
            risk_band = "Moderate"
        else:
            risk_band = "High"

        return {
            "cvd_probability": round(float(proba), 4),
            "risk_band": risk_band,
            "predicted_class": int(proba > 0.5),
            "model_used": self.model_card["model_name"],
        }


# Single shared instance -- loaded once when this module is first imported
predictor = CVDPredictor()
