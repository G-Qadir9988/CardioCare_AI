
"""
CardioCare AI - Prediction Request and Response Schemas
Aligned with Notebook 09 input validation.
"""

from typing import Literal, Optional

from pydantic import BaseModel, Field, ConfigDict


class PatientRecord(BaseModel):

    age_years: float = Field(
        ..., ge=1, le=120, allow_inf_nan=False
    )

    gender: Literal[1, 2]

    height_cm: float = Field(
        ..., ge=100, le=250, allow_inf_nan=False
    )

    weight_kg: float = Field(
        ..., ge=20, le=300, allow_inf_nan=False
    )

    ap_hi: float = Field(
        ..., ge=60, le=250, allow_inf_nan=False
    )

    ap_lo: float = Field(
        ..., ge=30, le=200, allow_inf_nan=False
    )

    cholesterol: Literal[1, 2, 3]

    gluc: Literal[1, 2, 3]

    smoke: Literal[0, 1]

    alco: Literal[0, 1]

    active: Literal[0, 1]

    model_config = ConfigDict(
        json_schema_extra={
            "example": {
                "age_years": 55,
                "gender": 2,
                "height_cm": 175,
                "weight_kg": 90,
                "ap_hi": 150,
                "ap_lo": 95,
                "cholesterol": 3,
                "gluc": 2,
                "smoke": 1,
                "alco": 0,
                "active": 0,
            }
        }
    )


class PredictionResult(BaseModel):

    cvd_probability: float = Field(
        ..., ge=0, le=1
    )

    risk_band: Literal["Low", "Moderate", "High"]

    predicted_class: Literal[0, 1]

    model_used: str
    prediction_id: Optional[str] = None

    model_config = ConfigDict(
        protected_namespaces=()
    )
