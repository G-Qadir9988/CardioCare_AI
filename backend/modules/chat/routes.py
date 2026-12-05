
"""
============================================================
CardioCare AI - AI Chatbot Module
============================================================

POST /chat:
Sends the authenticated user's message to Google Gemini
and returns the AI-generated response.

Features:
- Google Gen AI SDK
- Firebase user authentication
- Configurable Gemini model
- Request timeout protection
- Limited API retries
- Input validation
- Structured error handling
- Healthcare system instructions
- Existing Flutter response compatibility
============================================================
"""

import os
import time
import asyncio
import logging

from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    status
)

from pydantic import BaseModel, Field

from google import genai
from google.genai import types, errors

from modules.auth.dependencies import get_current_user


# ============================================================
# 1. LOGGER AND ROUTER CONFIGURATION
# ============================================================

logger = logging.getLogger("CardioCare_AI")

router = APIRouter(
    prefix="/chat",
    tags=["AI Chatbot"]
)


# ============================================================
# 2. SYSTEM INSTRUCTIONS
# ============================================================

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


# ============================================================
# 3. ADDITIONAL HEALTHCARE SAFETY INSTRUCTIONS
# ============================================================

SYSTEM_INSTRUCTION += (
    "\n\nAdditional healthcare safety instructions:\n"
    "- Provide general educational health information only.\n"
    "- Do not provide a definitive medical diagnosis.\n"
    "- Do not prescribe medications or change prescribed doses.\n"
    "- Do not present CardioCare AI predictions as confirmed diagnoses.\n"
    "- Explain that model-estimated probabilities are not "
    "independently validated clinical risk estimates.\n"
    "- For severe chest pain, breathing difficulties, fainting, "
    "or other emergency symptoms, advise seeking immediate "
    "emergency medical assistance.\n"
    "- Do not invent patient measurements or medical records.\n"
    "- Keep responses clear, relevant, and reasonably concise."
)


# ============================================================
# 4. GEMINI CONFIGURATION
# ============================================================

# Can be changed through backend/.env without modifying code.

GEMINI_MODEL = os.getenv(
    "GEMINI_MODEL",
    "gemini-3.5-flash"
)

# Maximum SDK HTTP request time in milliseconds.

GEMINI_HTTP_TIMEOUT_MS = 35000

# Maximum asynchronous generation time in seconds.

GEMINI_TIMEOUT_SECONDS = 40

# Limit the generated response length.

GEMINI_MAX_OUTPUT_TOKENS = 1024


# ============================================================
# 5. CHAT REQUEST SCHEMA
# ============================================================

class ChatRequest(BaseModel):

    message: str = Field(
        ...,
        min_length=1,
        max_length=4000,
        description="Message sent to the CardioCare AI assistant"
    )


# ============================================================
# 6. CHAT RESPONSE SCHEMA
# ============================================================

class ChatResponse(BaseModel):

    status: str

    user_message: str

    ai_response: str


# ============================================================
# 7. AI CHATBOT ENDPOINT
# ============================================================

@router.post("", response_model=ChatResponse)
@router.post("/", response_model=ChatResponse)

async def chat_with_ai(
    payload: ChatRequest,
    user: dict = Depends(get_current_user)
):

    """
    Process a message from an authenticated user.

    Returns:
        status
        user_message
        ai_response

    The existing Flutter response structure is preserved.
    """

    # --------------------------------------------------------
    # Step 1: Verify Firebase authentication
    # --------------------------------------------------------

    uid = user.get("uid")

    if not uid:

        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User authentication failed."
        )


    # --------------------------------------------------------
    # Step 2: Validate the user's message
    # --------------------------------------------------------

    message = payload.message.strip()

    if not message:

        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Message cannot be empty."
        )


    # --------------------------------------------------------
    # Step 3: Verify Gemini API configuration
    # --------------------------------------------------------

    api_key = os.getenv("GEMINI_API_KEY")

    if not api_key or not api_key.strip():

        logger.error(
            "GEMINI_API_KEY is missing from backend/.env"
        )

        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Gemini API key is not configured."
        )


    # --------------------------------------------------------
    # Step 4: Record request start time
    # --------------------------------------------------------

    started_at = time.monotonic()

    logger.info(
        "Chatbot request started. Model=%s",
        GEMINI_MODEL
    )


    # --------------------------------------------------------
    # Step 5: Create Gemini client and generate response
    # --------------------------------------------------------

    try:

        async def generate_reply():

            async with genai.Client(

                api_key=api_key,

                http_options=types.HttpOptions(

                    timeout=GEMINI_HTTP_TIMEOUT_MS,

                    retry_options=types.HttpRetryOptions(

                        attempts=1

                    )

                )

            ).aio as client:

                response = await client.models.generate_content(

                    model=GEMINI_MODEL,

                    contents=message,

                    config=types.GenerateContentConfig(

                        system_instruction=SYSTEM_INSTRUCTION,

                        temperature=0.4,

                        max_output_tokens=GEMINI_MAX_OUTPUT_TOKENS

                    )

                )

                return response.text

        # Bound the complete asynchronous provider operation.

        reply = await asyncio.wait_for(

            generate_reply(),

            timeout=GEMINI_TIMEOUT_SECONDS

        )


        # ----------------------------------------------------
        # Step 6: Validate Gemini response
        # ----------------------------------------------------

        if not reply or not reply.strip():

            logger.warning(
                "Gemini returned an empty response."
            )

            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="The AI assistant returned an empty response."
            )


        # ----------------------------------------------------
        # Step 7: Calculate request duration
        # ----------------------------------------------------

        elapsed = time.monotonic() - started_at

        logger.info(
            "Gemini response generated successfully. "
            "Model=%s, Duration=%.2f seconds",
            GEMINI_MODEL,
            elapsed
        )


        # ----------------------------------------------------
        # Step 8: Return successful response
        # ----------------------------------------------------

        return {

            "status": "success",

            "user_message": payload.message,

            "ai_response": reply.strip()

        }


    # ========================================================
    # 8. TIMEOUT ERROR HANDLING
    # ========================================================

    except (asyncio.TimeoutError, TimeoutError):

        elapsed = time.monotonic() - started_at

        logger.warning(

            "Gemini request timed out after %.2f seconds",

            elapsed

        )

        raise HTTPException(

            status_code=status.HTTP_504_GATEWAY_TIMEOUT,

            detail=(

                "The AI assistant took too long to respond. "
                "Please try again."

            )

        )


    # ========================================================
    # 9. GEMINI API ERROR HANDLING
    # ========================================================

    except errors.APIError as e:

        error_code = getattr(e, "code", None)

        logger.error(

            "Gemini API error. Model=%s, ErrorCode=%s",

            GEMINI_MODEL,

            error_code

        )


        # ----------------------------------------------------
        # API quota or rate limit exceeded
        # ----------------------------------------------------

        if error_code == 429:

            raise HTTPException(

                status_code=status.HTTP_429_TOO_MANY_REQUESTS,

                detail=(

                    "Gemini API quota or rate limit exceeded. "
                    "Please try again later."

                )

            )


        # ----------------------------------------------------
        # Invalid API key or permission denied
        # ----------------------------------------------------

        if error_code in (401, 403):

            raise HTTPException(

                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,

                detail=(

                    "Gemini authentication or permission failed. "
                    "Check the backend API configuration."

                )

            )


        # ----------------------------------------------------
        # Configured Gemini model unavailable
        # ----------------------------------------------------

        if error_code == 404:

            raise HTTPException(

                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,

                detail=(

                    "The configured Gemini model is unavailable. "
                    "Check GEMINI_MODEL in backend/.env."

                )

            )


        # ----------------------------------------------------
        # Provider-side timeout
        # ----------------------------------------------------

        if error_code in (408, 504):

            raise HTTPException(

                status_code=status.HTTP_504_GATEWAY_TIMEOUT,

                detail="Gemini API request timed out."

            )


        # ----------------------------------------------------
        # Temporary Gemini service failure
        # ----------------------------------------------------

        if error_code in (500, 502, 503):

            raise HTTPException(

                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,

                detail=(

                    "Gemini service is temporarily unavailable. "
                    "Please try again later."

                )

            )


        # ----------------------------------------------------
        # Other Gemini API errors
        # ----------------------------------------------------

        raise HTTPException(

            status_code=status.HTTP_502_BAD_GATEWAY,

            detail=(

                "Unable to generate a response from Gemini. "
                "Check the backend configuration."

            )

        )


    # ========================================================
    # 10. PRESERVE EXISTING HTTP EXCEPTIONS
    # ========================================================

    except HTTPException:

        raise


    # ========================================================
    # 11. UNEXPECTED ERROR HANDLING
    # ========================================================

    except Exception as e:

        logger.error(

            "Unexpected chatbot error. Type=%s",

            type(e).__name__

        )

        # Do not expose private API credentials,
        # internal configuration, or stack traces to users.

        raise HTTPException(

            status_code=status.HTTP_502_BAD_GATEWAY,

            detail=(

                "Unable to connect to the AI assistant. "
                "Please check the connection and try again."

            )

        )
