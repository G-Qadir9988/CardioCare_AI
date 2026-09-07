"""
Recommendation Module - Request/Response Schemas
"""

from typing import List, Optional
from pydantic import BaseModel

from modules.prediction.schemas import PatientRecord


class RecommendationRequest(BaseModel):
    """Optional explicit payload: lets the frontend request recommendations
    right after a /predict call without waiting on a second Firestore read."""
    record: PatientRecord
    risk_band: str


class RecommendationResult(BaseModel):
    risk_band: str
    summary: str
    checkup_frequency: str
    diet: List[str]
    exercise: List[str]
    lifestyle: List[str]
    priority_flags: List[str]
    source: str  # "latest_prediction" | "provided"
    generated_at: Optional[str] = None
