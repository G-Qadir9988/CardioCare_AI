from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
import os
import google.generativeai as genai
from modules.auth.dependencies import get_current_user

router = APIRouter(prefix="/chat", tags=["AI Chatbot"])

GEMINI_KEY = os.getenv("GEMINI_API_KEY")
if not GEMINI_KEY:
    raise RuntimeError(
        "GEMINI_API_KEY not found. Create a .env file in backend/ with: "
        "GEMINI_API_KEY=your_key_here"
    )
genai.configure(api_key=GEMINI_KEY)

class ChatRequest(BaseModel):
    message: str

@router.post("/")
async def chat_with_ai(payload: ChatRequest, user: dict = Depends(get_current_user)):
    try:
        system_instruction = (
            "You are the virtual health assistant of CardioCare AI. You will only provide "
            "professional and safe advice regarding cardiovascular health, hypertension, diet, and lifestyle tips. "
            "You are not a doctor, so always advise consulting a medical professional in case of emergency."
        )

        model = genai.GenerativeModel(
            model_name="gemini-3.6-flash",
            system_instruction=system_instruction
        )

        response = model.generate_content(payload.message)

        return {
            "status": "success",
            "user_message": payload.message,
            "ai_response": response.text
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))