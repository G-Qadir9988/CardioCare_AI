"""
Auth Module - Firebase ID Token Verification
The mobile app (Flutter) signs the user in with Firebase Auth on the client
side and gets an ID token. Every protected backend route requires that token
in the Authorization header: "Bearer <token>". This file verifies it.
"""

import logging
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

from firebase_config import auth

logger = logging.getLogger("CardioCare_AI")

bearer_scheme = HTTPBearer()


async def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
) -> dict:
    id_token = credentials.credentials

    try:
        decoded_token = auth.verify_id_token(id_token, clock_skew_seconds=60)
        return decoded_token
    except Exception as e:
        logger.warning("Token verification failed: %s", e)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired authentication token.",
        )