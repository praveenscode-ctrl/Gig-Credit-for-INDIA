"""
Mem0 — Persistent Explainability Memory (Backend Service)
==========================================================
Stores and retrieves a user's score history, prior advice,
and whether they acted on recommendations across sessions.

This backend service mirrors the Flutter Mem0Service and
provides the server-side persistence layer that syncs with
the Mem0 cloud platform.

Integration Points:
  - POST /score/store   → also pushes to Mem0
  - GET  /score/history → also pulls from Mem0
  - POST /explain/delta → compares current vs Mem0 history
"""

import os
import httpx
import logging
from datetime import datetime
from typing import Optional

logger = logging.getLogger("mem0_service")

MEM0_API_KEY = os.getenv("MEM0_API_KEY", "")
MEM0_BASE_URL = "https://api.mem0.ai/v1"


class Mem0Backend:
    """Server-side Mem0 integration for persistent score memory."""

    def __init__(self, api_key: str = MEM0_API_KEY):
        self.api_key = api_key
        self.headers = {
            "Authorization": f"Token {api_key}",
            "Content-Type": "application/json",
        }

    async def store_score_memory(
        self,
        user_id: str,
        score: int,
        grade: str,
        risk_band: str,
        strengths: list[str],
        concerns: list[str],
        advice: list[str],
    ) -> bool:
        """Push a score event to Mem0 for cross-session persistence."""
        if not self.api_key:
            logger.warning("Mem0 API key not set — skipping cloud store")
            return False

        memory_text = (
            f"GigCredit Score Report — {datetime.utcnow().isoformat()}\n"
            f"Score: {score} | Grade: {grade} | Risk: {risk_band}\n"
            f"Strengths: {', '.join(strengths[:5])}\n"
            f"Concerns: {', '.join(concerns[:5])}\n"
            f"Advice: {'; '.join(advice[:5])}"
        )

        payload = {
            "messages": [{"role": "user", "content": memory_text}],
            "user_id": user_id,
            "metadata": {
                "type": "score_event",
                "score": score,
                "grade": grade,
                "risk_band": risk_band,
                "generated_at": datetime.utcnow().isoformat(),
                "app": "gigcredit",
            },
        }

        try:
            async with httpx.AsyncClient(timeout=15) as client:
                resp = await client.post(
                    f"{MEM0_BASE_URL}/memories/",
                    headers=self.headers,
                    json=payload,
                )
                if resp.status_code in (200, 201):
                    logger.info(f"Mem0: Stored score memory for user {user_id}")
                    return True
                else:
                    logger.warning(f"Mem0 store failed: HTTP {resp.status_code}")
                    return False
        except Exception as e:
            logger.warning(f"Mem0 store error: {e}")
            return False

    async def get_score_history(self, user_id: str) -> list[dict]:
        """Retrieve all previous score memories for a user."""
        if not self.api_key:
            return []

        try:
            async with httpx.AsyncClient(timeout=10) as client:
                resp = await client.get(
                    f"{MEM0_BASE_URL}/memories/",
                    headers=self.headers,
                    params={"user_id": user_id},
                )
                if resp.status_code == 200:
                    data = resp.json()
                    memories = data.get("results", [])
                    return [
                        {
                            "score": m["metadata"].get("score", 0),
                            "grade": m["metadata"].get("grade", "N/A"),
                            "risk_band": m["metadata"].get("risk_band", "Unknown"),
                            "generated_at": m["metadata"].get("generated_at", ""),
                        }
                        for m in memories
                        if m.get("metadata", {}).get("type") == "score_event"
                        and m.get("metadata", {}).get("app") == "gigcredit"
                    ]
        except Exception as e:
            logger.warning(f"Mem0 fetch error: {e}")
        return []

    async def compute_delta(
        self, user_id: str, current_score: int
    ) -> Optional[dict]:
        """Compare current score against most recent Mem0 memory."""
        history = await self.get_score_history(user_id)
        if not history:
            return None

        # Sort by date descending
        history.sort(key=lambda x: x.get("generated_at", ""), reverse=True)
        prev = history[0]
        prev_score = prev.get("score", 0)
        delta = current_score - prev_score

        return {
            "previous_score": prev_score,
            "previous_grade": prev.get("grade", "N/A"),
            "previous_date": prev.get("generated_at", ""),
            "delta": delta,
            "direction": "improved" if delta > 0 else ("declined" if delta < 0 else "unchanged"),
        }

    async def was_advised(self, user_id: str, topic: str) -> bool:
        """Search if user was previously given a specific piece of advice."""
        if not self.api_key:
            return False

        try:
            async with httpx.AsyncClient(timeout=10) as client:
                resp = await client.post(
                    f"{MEM0_BASE_URL}/memories/search/",
                    headers=self.headers,
                    json={
                        "query": topic,
                        "user_id": user_id,
                        "limit": 3,
                    },
                )
                if resp.status_code == 200:
                    data = resp.json()
                    return len(data.get("results", [])) > 0
        except Exception:
            pass
        return False


# Singleton instance for use across the backend
mem0 = Mem0Backend()
