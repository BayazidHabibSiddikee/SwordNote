"""Authenticated Pro-only proxy for Mathpix image recognition."""

from __future__ import annotations

import base64
import binascii
import os
import re
from datetime import datetime, timezone
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import BaseModel, Field

router = APIRouter()
MAX_IMAGE_BYTES = 1_500_000


class MathRecognitionRequest(BaseModel):
    image_base64: str = Field(min_length=4, max_length=2_100_000)


class MathRecognitionResponse(BaseModel):
    latex: str


class MoleculeRecognitionResponse(BaseModel):
    smiles: str


async def get_http_client():
    async with httpx.AsyncClient(timeout=httpx.Timeout(25.0)) as client:
        yield client


async def _authenticated_pro_user(
    authorization: str,
    http: httpx.AsyncClient,
) -> dict:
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
        except ValueError:
            raise HTTPException(status_code=403, detail="Invalid subscription entitlement")
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if expires_at <= datetime.now(timezone.utc):
            raise HTTPException(status_code=403, detail="Pro subscription expired")
    return user


@router.post("/math/recognize", response_model=MathRecognitionResponse)
async def recognize_math(
    request: MathRecognitionRequest,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    await _authenticated_pro_user(authorization, http)

    app_id = os.getenv("MATHPIX_APP_ID", "")
    app_key = os.getenv("MATHPIX_APP_KEY", "")
    if not app_id or not app_key:
        raise HTTPException(status_code=503, detail="Math recognition is not configured")

    try:
        image = base64.b64decode(request.image_base64, validate=True)
    except (binascii.Error, ValueError) as error:
        raise HTTPException(status_code=400, detail="Invalid base64 image") from error
    if not image or len(image) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image is empty or exceeds the size limit")

    if image.startswith(b"\x89PNG\r\n\x1a\n"):
        mime_type = "image/png"
    elif image.startswith(b"\xff\xd8\xff"):
        mime_type = "image/jpeg"
    else:
        raise HTTPException(status_code=400, detail="Only PNG and JPEG images are supported")

    try:
        response = await http.post(
            "https://api.mathpix.com/v3/text",
            headers={"app_id": app_id, "app_key": app_key},
            json={"src": f"data:{mime_type};base64,{request.image_base64}", "formats": ["latex_styled"]},
        )
    except httpx.HTTPError as error:
        raise HTTPException(status_code=502, detail="Math recognition service unavailable") from error
    if response.status_code != 200:
        raise HTTPException(status_code=502, detail="Math recognition request failed")
    try:
        result = response.json()
    except ValueError as error:
        raise HTTPException(status_code=502, detail="Invalid math recognition response") from error
    latex = result.get("latex_styled") if isinstance(result, dict) else None
    if not isinstance(latex, str) or not latex.strip():
        latex = result.get("text") if isinstance(result, dict) else None
    if not isinstance(latex, str) or not latex.strip():
        raise HTTPException(status_code=422, detail="No equation was recognized")
    return MathRecognitionResponse(latex=latex.strip())


@router.post("/chemistry/recognize", response_model=MoleculeRecognitionResponse)
async def recognize_molecule(
    request: MathRecognitionRequest,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    await _authenticated_pro_user(authorization, http)
    app_id = os.getenv("MATHPIX_APP_ID", "")
    app_key = os.getenv("MATHPIX_APP_KEY", "")
    if not app_id or not app_key:
        raise HTTPException(status_code=503, detail="Chemistry recognition is not configured")
    try:
        image = base64.b64decode(request.image_base64, validate=True)
    except (binascii.Error, ValueError) as error:
        raise HTTPException(status_code=400, detail="Invalid base64 image") from error
    if not image or len(image) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image is empty or exceeds the size limit")
    if image.startswith(b"\x89PNG\r\n\x1a\n"):
        mime_type = "image/png"
    elif image.startswith(b"\xff\xd8\xff"):
        mime_type = "image/jpeg"
    else:
        raise HTTPException(status_code=400, detail="Only PNG and JPEG images are supported")
    try:
        response = await http.post(
            "https://api.mathpix.com/v3/text",
            headers={"app_id": app_id, "app_key": app_key},
            json={"src": f"data:{mime_type};base64,{request.image_base64}", "formats": ["text"], "include_smiles": True},
        )
    except httpx.HTTPError as error:
        raise HTTPException(status_code=502, detail="Chemistry recognition service unavailable") from error
    if response.status_code != 200:
        raise HTTPException(status_code=502, detail="Chemistry recognition request failed")
    try:
        result = response.json()
    except ValueError as error:
        raise HTTPException(status_code=502, detail="Invalid chemistry recognition response") from error
    text = result.get("text") if isinstance(result, dict) else None
    match = re.search(r"<smiles(?:\s+[^>]*)?>(.*?)</smiles>", text, re.IGNORECASE | re.DOTALL) if isinstance(text, str) else None
    smiles = match.group(1).strip() if match else ""
    if not smiles:
        raise HTTPException(status_code=422, detail="No molecule structure was recognized")
    return MoleculeRecognitionResponse(smiles=smiles)
