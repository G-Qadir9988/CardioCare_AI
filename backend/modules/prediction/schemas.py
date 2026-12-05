"""
Prediction Module - Request/Response Schemas
Field names and constraints mirror RAW_INPUT_SCHEMA from
09_Real_Life_Prediction.ipynb exactly, so the API behaves identically
to the notebook's predict_cvd_risk() function.
"""

from pydantic import BaseModel, Field
from typing import Optional


class PatientRecord(BaseModel):
    age_years: float = Field(..., ge=1, le=120, description="Age in years")
    gender: int = Field(..., description="1=female, 2=male")
    height_cm: float = Field(..., ge=100, le=250)
    weight_kg: float = Field(..., ge=20, le=300)
    ap_hi: float = Field(..., ge=60, le=250, description="Systolic blood pressure")
    ap_lo: float = Field(..., ge=30, le=200, description="Diastolic blood pressure")
    cholesterol: int = Field(..., description="1=normal, 2=above normal, 3=well above normal")
    gluc: int = Field(..., description="1=normal, 2=above normal, 3=well above normal")
    smoke: int = Field(..., description="0=no, 1=yes")
    alco: int = Field(..., description="0=no, 1=yes")
    active: int = Field(..., description="0=no, 1=yes (physically active)")

    class Config:
        json_schema_extra = {
            "example": {
                "age_years": 55, "gender": 2, "height_cm": 175, "weight_kg": 90,
                "ap_hi": 150, "ap_lo": 95, "cholesterol": 3, "gluc": 2,
                "smoke": 1, "alco": 0, "active": 0,
            }
        }


class PredictionResult(BaseModel):
    cvd_probability: float
    risk_band: str
    predicted_class: int
    model_used: str
    prediction_id: Optional[str] = None

    model_config = {
        "protected_namespaces": ()
    }
