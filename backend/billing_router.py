"""Stripe subscription checkout, portal, and verified webhook handling."""

from __future__ import annotations

import hashlib
import hmac
import json
import os
import time
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import BaseModel

from optional_services import get_http_client

router = APIRouter()


class CheckoutResponse(BaseModel):
    url: str


async def _authenticated_user(authorization: str, http: httpx.AsyncClient) -> dict:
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
    if not isinstance(user, dict) or not user.get("id"):
        raise HTTPException(status_code=503, detail="Invalid authentication response")
    return user


async def _stripe_request(http: httpx.AsyncClient, path: str, data: dict) -> dict:
    secret = os.getenv("STRIPE_SECRET_KEY", "")
    if not secret:
        raise HTTPException(status_code=503, detail="Billing is not configured")
    try:
        response = await http.post(
            f"https://api.stripe.com/v1/{path}",
            auth=(secret, ""),
            data=data,
        )
    except httpx.HTTPError as error:
        raise HTTPException(status_code=502, detail="Billing service unavailable") from error
    if response.status_code >= 400:
        raise HTTPException(status_code=502, detail="Billing service rejected the request")
    try:
        payload = response.json()
    except ValueError as error:
        raise HTTPException(status_code=502, detail="Invalid billing response") from error
    if not isinstance(payload, dict):
        raise HTTPException(status_code=502, detail="Invalid billing response")
    return payload


@router.post("/billing/checkout", response_model=CheckoutResponse)
async def create_checkout(
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    user = await _authenticated_user(authorization, http)
    metadata = user.get("app_metadata", {})
    if isinstance(metadata, dict) and metadata.get("subscription_tier") == "pro":
        raise HTTPException(status_code=409, detail="Pro is already active")

    price_id = os.getenv("STRIPE_PRO_PRICE_ID", "")
    success_url = os.getenv("STRIPE_SUCCESS_URL", "")
    cancel_url = os.getenv("STRIPE_CANCEL_URL", "")
    if not price_id or not success_url or not cancel_url:
        raise HTTPException(status_code=503, detail="Subscription checkout is not configured")
    data = {
        "mode": "subscription",
        "line_items[0][price]": price_id,
        "line_items[0][quantity]": "1",
        "client_reference_id": str(user["id"]),
        "metadata[user_id]": str(user["id"]),
        "subscription_data[metadata][user_id]": str(user["id"]),
        "success_url": success_url,
        "cancel_url": cancel_url,
    }
    email = user.get("email")
    if isinstance(email, str) and email:
        data["customer_email"] = email
    session = await _stripe_request(http, "checkout/sessions", data)
    url = session.get("url")
    if not isinstance(url, str) or not url.startswith("https://checkout.stripe.com/"):
        raise HTTPException(status_code=502, detail="Billing service returned an invalid checkout URL")
    return CheckoutResponse(url=url)


@router.post("/billing/portal", response_model=CheckoutResponse)
async def create_portal(
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    user = await _authenticated_user(authorization, http)
    metadata = user.get("app_metadata", {})
    customer_id = metadata.get("stripe_customer_id") if isinstance(metadata, dict) else None
    return_url = os.getenv("STRIPE_BILLING_RETURN_URL", "")
    if not isinstance(customer_id, str) or not customer_id or not return_url:
        raise HTTPException(status_code=409, detail="No active Stripe customer portal is available")
    session = await _stripe_request(
        http,
        "billing_portal/sessions",
        {"customer": customer_id, "return_url": return_url},
    )
    url = session.get("url")
    if not isinstance(url, str) or not url.startswith("https://billing.stripe.com/"):
        raise HTTPException(status_code=502, detail="Billing service returned an invalid portal URL")
    return CheckoutResponse(url=url)


def _verify_signature(payload: bytes, signature: str | None, secret: str) -> bool:
    if not signature or not secret:
        return False
    values: dict[str, list[str]] = {}
    for part in signature.split(","):
        key, separator, value = part.partition("=")
        if separator:
            values.setdefault(key, []).append(value)
    timestamps = values.get("t", [])
    if not timestamps or not values.get("v1"):
        return False
    try:
        timestamp = int(timestamps[0])
    except ValueError:
        return False
    if abs(time.time() - timestamp) > 300:
        return False
    signed = timestamps[0].encode() + b"." + payload
    expected = hmac.new(secret.encode(), signed, hashlib.sha256).hexdigest()
    return any(hmac.compare_digest(expected, digest) for digest in values["v1"])


async def _set_subscription_metadata(
    http: httpx.AsyncClient,
    user_id: str,
    metadata: dict,
) -> None:
    supabase_url = os.getenv("SUPABASE_URL", "").rstrip("/")
    service_key = os.getenv("SUPABASE_SERVICE_ROLE_KEY", "")
    if not supabase_url or not service_key:
        raise HTTPException(status_code=503, detail="Subscription provisioning is not configured")
    url = f"{supabase_url}/auth/v1/admin/users/{user_id}"
    headers = {"Authorization": f"Bearer {service_key}", "apikey": service_key}
    try:
        current = await http.get(url, headers=headers)
        if current.status_code != 200:
            raise HTTPException(status_code=502, detail="Could not read subscription account")
        current_user = current.json()
        current_metadata = current_user.get("app_metadata", {})
        merged = dict(current_metadata) if isinstance(current_metadata, dict) else {}
        incoming_time = metadata.get("stripe_event_created")
        current_time = merged.get("stripe_event_created")
        if (
            isinstance(incoming_time, (int, float))
            and isinstance(current_time, (int, float))
            and incoming_time < current_time
        ):
            return
        merged.update(metadata)
        updated = await http.put(url, headers=headers, json={"app_metadata": merged})
    except httpx.HTTPError as error:
        raise HTTPException(status_code=502, detail="Could not update subscription account") from error
    if updated.status_code != 200:
        raise HTTPException(status_code=502, detail="Could not update subscription account")


@router.post("/billing/webhook")
async def stripe_webhook(
    request: Request,
    stripe_signature: Annotated[str | None, Header(alias="Stripe-Signature")] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    payload = await request.body()
    secret = os.getenv("STRIPE_WEBHOOK_SECRET", "")
    if not _verify_signature(payload, stripe_signature, secret):
        raise HTTPException(status_code=400, detail="Invalid Stripe signature")
    try:
        event = json.loads(payload)
    except (ValueError, UnicodeDecodeError) as error:
        raise HTTPException(status_code=400, detail="Invalid Stripe event") from error
    if not isinstance(event, dict):
        raise HTTPException(status_code=400, detail="Invalid Stripe event")

    event_type = event.get("type")
    data = event.get("data")
    subscription = data.get("object") if isinstance(data, dict) else None
    if event_type not in {
        "customer.subscription.created",
        "customer.subscription.updated",
        "customer.subscription.deleted",
    }:
        return {"received": True}
    if not isinstance(subscription, dict):
        raise HTTPException(status_code=400, detail="Invalid subscription event")
    metadata = subscription.get("metadata", {})
    user_id = metadata.get("user_id") if isinstance(metadata, dict) else None
    if not isinstance(user_id, str) or not user_id:
        raise HTTPException(status_code=400, detail="Subscription event has no user mapping")

    status = subscription.get("status")
    period_end = subscription.get("current_period_end")
    active = (
        event_type != "customer.subscription.deleted"
        and status in {"active", "trialing"}
        and isinstance(period_end, (int, float))
        and period_end > time.time()
    )
    app_metadata = {
        "subscription_tier": "pro" if active else "free",
        "subscription_expires_at": (
            time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(period_end))
            if active and isinstance(period_end, (int, float))
            else None
        ),
        "stripe_customer_id": subscription.get("customer"),
        "stripe_subscription_id": subscription.get("id"),
        "stripe_event_created": event.get("created", 0),
    }
    await _set_subscription_metadata(http, user_id, app_metadata)
    return {"received": True}
