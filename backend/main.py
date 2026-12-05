"""
CardioCare AI - Backend Entry Point
Run locally with:   uvicorn main:app --reload
Swagger docs at:    http://127.0.0.1:8000/docs
"""

import sys
import logging
from dotenv import load_dotenv

# 1. Load environment variables (.env) before importing routers
load_dotenv()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPBearer

from config import APP_NAME, APP_VERSION, ALLOWED_ORIGINS

# ===== Logging (same style as the ML notebooks, for consistency) =====
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    handlers=[logging.StreamHandler(sys.stdout)],
    force=True,
)
logger = logging.getLogger("CardioCare_AI")

# ===== App =====
security = HTTPBearer()

app = FastAPI(
    title=APP_NAME, 
    version=APP_VERSION,
    swagger_ui_parameters={"persistAuthorization": True}
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=ALLOWED_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ===== Register module routers =====
# Imported after load_dotenv() so Firebase, ML model, and Gemini API keys are accessible
from modules.auth.routes import router as auth_router
from modules.health_data.routes import router as health_data_router
from modules.prediction.routes import router as prediction_router
from modules.alerts.routes import router as alerts_router
from modules.history.routes import router as history_router
from modules.chat.routes import router as chat_router
from modules.recommendations.routes import router as recommendations_router
from modules.reports.routes import router as reports_router
from modules.appointments.routes import router as appointments_router
from modules.notifications.routes import router as notifications_router

app.include_router(auth_router)
app.include_router(health_data_router)
app.include_router(prediction_router)
app.include_router(alerts_router)
app.include_router(history_router)
app.include_router(chat_router)
app.include_router(recommendations_router)
app.include_router(reports_router)
app.include_router(appointments_router)
app.include_router(notifications_router)


@app.get("/")
def root():
    return {"status": "running", "service": APP_NAME, "version": APP_VERSION}


@app.get("/health")
def health_check():
    """Simple liveness check -- useful once this is deployed."""
    return {"status": "healthy"}


@app.on_event("startup")
def on_startup():
    logger.info("%s v%s started successfully", APP_NAME, APP_VERSION)