"""Shared authentication and HTTP dependencies for optional backend routes."""

from __future__ import annotations

import os
from datetime import datetime, timezone

import httpx
from fastapi import HTTPException


async def get_http_client():
    async with httpx.AsyncClient(timeout=httpx.Timeout(25.0)) as client:
        yield client


async def authenticated_pro_user(authorization: str, http: httpx.AsyncClient) -> dict:
    supabase_url = os.getenv("SUPABASE_URL", "").rstrip("/")
    supabase_key = os.getenv("SUPABASE_PUBLISHABLE_KEY", "")
    if not supabase_url or not supabase_key:
        raise HTTPException(status_code=503, detail="Authentication is not configured")
    try:
        response = await http.get(
            f"{supabase_url}/auth/v1/user",
            headers={"Authorization": authorization, "apikey": supabase_key},
        )
    except httpx.HTTPError as error:
        raise HTTPException(status_code=503, detail="Authentication service unavailable") from error
    if response.status_code != 200:
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    try:
        user = response.json()
    except ValueError as error:
        raise HTTPException(status_code=503, detail="Invalid authentication response") from error
    metadata = user.get("app_metadata") if isinstance(user, dict) else None
    if not isinstance(metadata, dict) or metadata.get("subscription_tier") != "pro":
        raise HTTPException(status_code=403, detail="Pro subscription required")
    expiry = metadata.get("subscription_expires_at")
    if isinstance(expiry, str):
        try:
            expires_at = datetime.fromisoformat(expiry.replace("Z", "+00:00"))
        except ValueError as error:
            raise HTTPException(status_code=403, detail="Invalid subscription entitlement") from error
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if expires_at <= datetime.now(timezone.utc):
            raise HTTPException(status_code=403, detail="Pro subscription expired")
    return user
