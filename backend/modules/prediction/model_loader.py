
"""
CardioCare AI - Prediction Model Loader

Loads the verified Fine-Tuned LightGBM production bundle.
Matches Notebook 09 inference logic.
"""

import os
import logging
import joblib
import numpy as np
import pandas as pd

from sklearn.utils.validation import check_is_fitted

from config import (
    MODEL_BUNDLE_PATH,
    RISK_LOW_THRESHOLD,
    RISK_MODERATE_THRESHOLD,
)

logger = logging.getLogger("CardioCare_AI")


class InputValidationError(ValueError):
    pass


class CVDPredictor:

    """Verified LightGBM model, scaler and feature order."""

    def __init__(self, bundle_path=MODEL_BUNDLE_PATH):

        if not os.path.isfile(bundle_path):
            raise FileNotFoundError(
                f"Production model not found: {bundle_path}"
            )

        bundle = joblib.load(bundle_path)

        self.model = bundle["model"]
        self.scaler = bundle["scaler"]
        self.feature_names = list(bundle["feature_names"])
        self.model_card = bundle["model_card"]

        expected_features = [
            "age",
            "gender",
            "height",
            "weight",
            "ap_hi",
            "ap_lo",
            "cholesterol",
            "gluc",
            "smoke",
            "alco",
            "active",
            "bmi",
        ]

        if self.feature_names != expected_features:
            raise RuntimeError("Model feature order mismatch!")

        check_is_fitted(self.model)
        check_is_fitted(self.scaler)

        if type(self.model).__name__ != "LGBMClassifier":
            raise RuntimeError("Unexpected production model!")

        if self.model.n_features_in_ != 12:
            raise RuntimeError("Invalid model feature count!")

        if self.scaler.n_features_in_ != 12:
            raise RuntimeError("Invalid scaler feature count!")

        for estimator in (self.model, self.scaler):
            names = getattr(estimator, "feature_names_in_", None)
            if names is not None and list(names) != self.feature_names:
                raise RuntimeError("Estimator feature order mismatch!")

        self.positive_index = list(
            self.model.classes_
        ).index(1)

        logger.info(
            "Verified production model: %s",
            self.model_card["model_name"],
        )

        logger.info(
            "Evaluation accuracy: %.4f%%",
            self.model_card["metrics_on_test_set"]["Accuracy"],
        )

        logger.info("All 12 model features verified.")

    def _engineer_features(self, record: dict) -> pd.DataFrame:

        # Age must be converted into days
        age_days = record["age_years"] * 365.25

        # BMI calculation
        bmi = record["weight_kg"] / (
            (record["height_cm"] / 100) ** 2
        )

        row = {
            "age": age_days,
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

        raw_df = pd.DataFrame([row])[self.feature_names]

        if not np.isfinite(raw_df.to_numpy(dtype=float)).all():
            raise InputValidationError(
                "Input contains invalid numerical values."
            )

        return raw_df

    def predict(self, record: dict) -> dict:

        raw_df = self._engineer_features(record)

        # Preserve feature names after scaling
        scaled = pd.DataFrame(
            self.scaler.transform(raw_df),
            columns=self.feature_names,
            index=raw_df.index,
        )

        proba = float(
            self.model.predict_proba(scaled)[
                0, self.positive_index
            ]
        )

        if not np.isfinite(proba) or not 0 <= proba <= 1:
            raise RuntimeError("Invalid model probability!")

        # Application-defined risk bands
        if proba < RISK_LOW_THRESHOLD:
            risk_band = "Low"

        elif proba < RISK_MODERATE_THRESHOLD:
            risk_band = "Moderate"

        else:
            risk_band = "High"

        return {
            "cvd_probability": round(proba, 4),
            "risk_band": risk_band,
            "predicted_class": int(proba >= 0.50),
            "model_used": self.model_card["model_name"],
        }


# Load model once per backend process
predictor = CVDPredictor()
