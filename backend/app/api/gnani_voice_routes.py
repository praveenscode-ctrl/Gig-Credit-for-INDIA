"""
Gnani AI — Voice-Based Multilingual TTS (Backend Proxy)
========================================================
Proxies Gnani AI Aura TTS requests from the Flutter app.
The Flutter app calls this endpoint with the score explanation
text and target language, and this service returns audio bytes.

This avoids embedding the Gnani AI API key directly in the
Flutter app binary.

Integration Points:
  - POST /api/voice/synthesize → returns WAV audio
"""

import os
import httpx
import logging
from fastapi import APIRouter, HTTPException
from fastapi.responses import Response
from pydantic import BaseModel

logger = logging.getLogger("gnani_voice")

router = APIRouter()

GNANI_API_KEY = os.getenv("GNANI_API_KEY", "")
GNANI_TTS_URL = "https://asr.gnani.ai/tts/v1/synthesize"

# Supported Indian languages
VOICE_MODELS = {
    "en": "en-IN-female-1",
    "ta": "ta-IN-female-1",
    "hi": "hi-IN-female-1",
    "te": "te-IN-female-1",
    "kn": "kn-IN-female-1",
}


class SynthesizeRequest(BaseModel):
    text: str
    language: str = "en"  # ISO 639-1 code


@router.post("/voice/synthesize")
async def synthesize_speech(req: SynthesizeRequest):
    """
    Convert score explanation text to spoken audio using Gnani AI.

    Accepts the translated explanation text (from Groq LLaMA 3.3-70B)
    and language code, returns WAV audio bytes.

    Supported languages: en (English), ta (Tamil), hi (Hindi),
    te (Telugu), kn (Kannada)
    """
    if not GNANI_API_KEY:
        raise HTTPException(
            status_code=503,
            detail="Gnani AI API key not configured"
        )

    voice_model = VOICE_MODELS.get(req.language, VOICE_MODELS["en"])

    logger.info(
        f"Gnani TTS: lang={req.language}, voice={voice_model}, "
        f"text_len={len(req.text)}"
    )

    try:
        async with httpx.AsyncClient(timeout=30) as client:
            resp = await client.post(
                GNANI_TTS_URL,
                headers={
                    "Authorization": f"Bearer {GNANI_API_KEY}",
                    "Content-Type": "application/json",
                    "Accept": "audio/wav",
                },
                json={
                    "text": req.text,
                    "lang": req.language,
                    "voice": voice_model,
                    "speed": 0.95,
                    "pitch": 1.0,
                    "format": "wav",
                    "sample_rate": 22050,
                },
            )

            if resp.status_code == 200:
                logger.info(f"Gnani TTS: {len(resp.content)} bytes audio")
                return Response(
                    content=resp.content,
                    media_type="audio/wav",
                    headers={
                        "Content-Disposition": "inline; filename=score_explanation.wav"
                    },
                )
            else:
                logger.warning(f"Gnani TTS failed: HTTP {resp.status_code}")
                raise HTTPException(
                    status_code=resp.status_code,
                    detail=f"Gnani AI TTS returned {resp.status_code}",
                )
    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="Gnani AI TTS timeout")
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Gnani TTS error: {e}")
        raise HTTPException(status_code=500, detail=str(e))
