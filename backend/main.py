"""
CardioCare AI - Backend Entry Point
Run locally with:  uvicorn main:app --reload
Swagger docs at:    http://127.0.0.1:8000/docs
"""

import sys
import logging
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
# Import happens here (not top of file) so Firebase + the ML model are
# initialized only once main.py actually runs, with clear startup logging.
from modules.auth.routes import router as auth_router
from modules.health_data.routes import router as health_data_router
from modules.prediction.routes import router as prediction_router
from modules.alerts.routes import router as alerts_router
from modules.history.routes import router as history_router
from modules.chat.routes import router as chat_router

app.include_router(auth_router)
app.include_router(health_data_router)
app.include_router(prediction_router)
app.include_router(alerts_router)
app.include_router(history_router)
app.include_router(chat_router)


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
