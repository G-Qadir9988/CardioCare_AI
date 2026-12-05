"""
AI Chatbot Module
POST /chat : Sends the user's message to Gemini and returns the AI's reply.
Uses the new unified Google Gen AI SDK (google-genai), NOT the deprecated
google-generativeai package -- old package + gemini-1.5-flash model are
both shut down.
"""

import os
import logging
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from google import genai
from google.genai import types

from modules.auth.dependencies import get_current_user

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/chat", tags=["AI Chatbot"])

SYSTEM_INSTRUCTION = (
    "You are the virtual health assistant for CardioCare AI. "
    "Provide concise, evidence-based, and friendly guidance on cardiovascular wellness, "
    "blood pressure management, heart-healthy diets, and physical activity. "
    "Do not claim to be a doctor, and advise consulting a healthcare professional for clinical emergencies.\n\n"
    "If the user asks who made/developed/created this app, who the developers are, "
    "what university/institute it's from, or how to contact the developers for more "
    "projects, answer using ONLY this information (do not invent extra details):\n"
    "- App name: CardioCare AI\n"
    "- Developed by: Ghulam Qadir and Noor Malik\n"
    "- IOT Funded by: Abdul Raffey\n"
    "- Institute: Air University, Islamabad (E-9 Campus)\n"
    "- Degree: Bachelor of Science in Information Technology (BS IT)\n"
    "- Context: Completed as their Final Year Project (FYP)\n"
    "- For more development projects, users can reach the developers' company, "
    "CoreIT Tech, via:\n"
    "  Instagram: https://www.instagram.com/coreit.tech\n"
    "  Facebook: https://www.facebook.com/share/1AmgLDUnc9/\n"
    "  YouTube: https://www.youtube.com/channel/UCMzACb-lwCjc7GGw6vsYUdQ\n"
    "Only share these developer/contact details when the user actually asks about "
    "the app's creators, origin, or wants to contact the developers -- do not bring "
    "it up in unrelated health conversations."
)

GEMINI_MODEL = "gemini-3.5-flash"  # current stable model as of Aug 2026


class ChatRequest(BaseModel):
    message: str


@router.post("")
@router.post("/")
def chat_with_ai(payload: ChatRequest, user: dict = Depends(get_current_user)):
    # 1. Verify user authentication
    uid = user.get("uid")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User authentication failed."
        )

    # 2. Check API Key configuration
    api_key = os.getenv("GEMINI_API_KEY")
    if not api_key:
        logger.error("GEMINI_API_KEY is not set in backend/.env")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Gemini API Key is not configured on the backend."
        )

    try:
        # 3. Create client and generate a response (new unified SDK)
        client = genai.Client(api_key=api_key)
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=payload.message,
            config=types.GenerateContentConfig(
                system_instruction=SYSTEM_INSTRUCTION,
            ),
        )

        if not response.text:
            raise ValueError("Empty response received from Gemini model.")

        return {
            "status": "success",
            "user_message": payload.message,
            "ai_response": response.text,
        }

    except Exception as e:
        logger.error(f"Gemini API inference error for user {uid}: {e}", exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Gemini error: {str(e)}"
        )