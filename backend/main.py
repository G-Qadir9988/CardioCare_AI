# backend/main.py
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
import joblib
import numpy as np
import os

app = FastAPI(
    title="CardioCare AI Core Production Backend",
    description="FastAPI Serving layer for data parsing, validation, and risk evaluation",
    version="1.0.0"
)

# Define the absolute path pointing to your saved model artifact inside ml-core
MODEL_PATH = os.path.join("..", "ml-core", "cardiocare_rf_model.pkl")

# Load your model artifact into memory securely
try:
    if os.path.exists(MODEL_PATH):
        model = joblib.load(MODEL_PATH)
        print("[+] CardioCare AI Model artifact successfully loaded into server memory.")
    else:
        model = None
        print(f"[-] Warning: Model file not found at {MODEL_PATH}. Prediction endpoints will be offline.")
except Exception as e:
    model = None
    print(f"[-] Critical error loading model file: {str(e)}")

# Define request validation schema matching the 21 feature inputs from your dataset
class VitalsPredictionRequest(BaseModel):
    HighBP: float = Field(..., description="1.0 if told blood pressure is high, else 0.0")
    HighChol: float = Field(..., description="1.0 if told blood cholesterol is high, else 0.0")
    CholCheck: float = Field(..., description="1.0 if cholesterol checked within 5 years, else 0.0")
    BMI: float = Field(..., ge=12, le=90, description="Body Mass Index value")
    Smoker: float = Field(..., description="1.0 if smoked >= 100 cigarettes in lifetime, else 0.0")
    Stroke: float = Field(..., description="1.0 if ever had a stroke, else 0.0")
    Diabetes: float = Field(..., description="0 = no, 1 = prediabetes, 2 = diabetes")
    PhysActivity: float = Field(..., description="1.0 if active in past 30 days, else 0.0")
    Fruits: float = Field(..., description="1.0 if consumes fruit >= 1 time per day, else 0.0")
    Veggies: float = Field(..., description="1.0 if consumes vegetables >= 1 time per day, else 0.0")
    HvyAlcoholConsump: float = Field(..., description="1.0 if heavy alcohol drinker, else 0.0")
    AnyHealthcare: float = Field(..., description="1.0 if has healthcare coverage, else 0.0")
    NoDocbcCost: float = Field(..., description="1.0 if couldn't see doctor due to cost, else 0.0")
    GenHlth: float = Field(..., ge=1, le=5, description="Self-reported general health: 1=Excellent to 5=Poor")
    MentHlth: float = Field(..., ge=0, le=30, description="Days mental health not good in past 30 days")
    PhysHlth: float = Field(..., ge=0, le=30, description="Days physical health not good in past 30 days")
    DiffWalk: float = Field(..., description="1.0 if serious difficulty walking/climbing stairs, else 0.0")
    Sex: float = Field(..., description="0.0 for Female, 1.0 for Male")
    Age: float = Field(..., ge=1, le=13, description="14-level age category mapping vector")
    Education: float = Field(..., ge=1, le=6, description="Education scale level")
    Income: float = Field(..., ge=1, le=8, description="Income scale level")

@app.get("/")
def check_status():
    return {
        "status": "online",
        "system": "CardioCare AI Core API Serving Layer",
        "model_loaded": model is not None
    }

@app.post("/predict", summary="Process patient health metrics to determine risk banding classification")
def predict_cardio_risk(metrics: VitalsPredictionRequest):
    if model is None:
        raise HTTPException(status_code=503, detail="Prediction model artifact is currently offline.")
        
    try:
        # Convert request parameters into a structured array for evaluation
        input_data = np.array([[
            metrics.HighBP, metrics.HighChol, metrics.CholCheck, metrics.BMI,
            metrics.Smoker, metrics.Stroke, metrics.Diabetes, metrics.PhysActivity,
            metrics.Fruits, metrics.Veggies, metrics.HvyAlcoholConsump, metrics.AnyHealthcare,
            metrics.NoDocbcCost, metrics.GenHlth, metrics.MentHlth, metrics.PhysHlth,
            metrics.DiffWalk, metrics.Sex, metrics.Age, metrics.Education, metrics.Income
        ]])
        
        # Calculate calibrated risk probability vector
        probability = model.predict_proba(input_data)[0][1]
        
        # Segment into risk bands according to system guidelines (low, medium, high)
        if probability < 0.35:
            risk_level = "LOW RISK"
            guidance = "Your cardiovascular indicators appear stable. Maintain your current active lifestyle habits."
        elif 0.35 <= probability < 0.65:
            risk_level = "MEDIUM RISK"
            guidance = "Elevated indicators detected. Consider reviewing nutritional targets and scheduling a routine physical check-up."
        else:
            risk_level = "HIGH RISK"
            guidance = "Significant predictive markers identified. We highly recommend consulting a healthcare professional for a comprehensive diagnostic review."
            
        return {
            "computed_probability": float(np.round(probability * 100, 2)),
            "risk_classification": risk_level,
            "guidance_narrative": guidance,
            "disclaimer": "Educational and awareness tool only. This output does not replace professional medical advice."
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Inference pipeline execution error: {str(e)}")