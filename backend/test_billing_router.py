"""Unit tests for billing checkout, webhook signature, and entitlement updates."""

import asyncio
import hashlib
import hmac
import json
import time
import unittest
from unittest.mock import patch

from fastapi import HTTPException
from starlette.requests import Request

from billing_router import _verify_signature, create_checkout, stripe_webhook


class FakeResponse:
    def __init__(self, status_code, body):
        self.status_code = status_code
        self._body = body

    def json(self):
        return self._body


class FakeHttp:
    def __init__(self, user=None):
        self.user = user or {
            "id": "user-123",
            "email": "student@example.test",
            "app_metadata": {"unrelated": "preserve-me"},
        }
        self.posts = []
        self.puts = []
        self.admin_metadata = {"unrelated": "preserve-me"}

    async def get(self, url, headers):
        if url.endswith("/auth/v1/user"):
            return FakeResponse(200, self.user)
        return FakeResponse(200, {"app_metadata": self.admin_metadata})

    async def post(self, url, **kwargs):
        self.posts.append((url, kwargs))
        return FakeResponse(200, {"url": "https://checkout.stripe.com/c/pay/session"})

    async def put(self, url, **kwargs):
        self.puts.append((url, kwargs))
        return FakeResponse(200, {})


def _signature(payload, secret, timestamp=None):
    timestamp = timestamp or int(time.time())
    signed = str(timestamp).encode() + b"." + payload
    digest = hmac.new(secret.encode(), signed, hashlib.sha256).hexdigest()
    return f"t={timestamp},v1={digest}"


class BillingRouterTests(unittest.TestCase):
    def setUp(self):
        self.env = patch.dict(
            "os.environ",
            {
                "SUPABASE_URL": "https://project.example",
                "SUPABASE_PUBLISHABLE_KEY": "public-key",
                "SUPABASE_SERVICE_ROLE_KEY": "service-key",
                "STRIPE_SECRET_KEY": "stripe-secret",
                "STRIPE_WEBHOOK_SECRET": "webhook-secret",
                "STRIPE_PRO_PRICE_ID": "price_monthly_pro",
                "STRIPE_SUCCESS_URL": "https://swordnote.example/success",
                "STRIPE_CANCEL_URL": "https://swordnote.example/account",
            },
            clear=False,
        )
        self.env.start()
        self.addCleanup(self.env.stop)

    def run_checkout(self, http, authorization="Bearer valid-token"):
        return asyncio.run(create_checkout(authorization=authorization, http=http))

    def test_checkout_is_authenticated_and_uses_server_price(self):
        http = FakeHttp()

        result = self.run_checkout(http)

        self.assertTrue(result.url.startswith("https://checkout.stripe.com/"))
        self.assertEqual(len(http.posts), 1)
        url, request = http.posts[0]
        self.assertEqual(url, "https://api.stripe.com/v1/checkout/sessions")
        self.assertEqual(request["data"]["mode"], "subscription")
        self.assertEqual(request["data"]["line_items[0][price]"], "price_monthly_pro")
        self.assertEqual(request["data"]["subscription_data[metadata][user_id]"], "user-123")
        self.assertNotIn("stripe-secret", request["data"].values())

    def test_checkout_rejects_missing_authentication(self):
        http = FakeHttp()

        with self.assertRaises(HTTPException) as error:
            self.run_checkout(http, authorization=None)

        self.assertEqual(error.exception.status_code, 401)
        self.assertEqual(http.posts, [])

    def test_signature_verification_rejects_tampered_and_stale_payloads(self):
        payload = b'{"type":"customer.subscription.updated"}'
        signature = _signature(payload, "webhook-secret")
        self.assertTrue(_verify_signature(payload, signature, "webhook-secret"))
        self.assertFalse(_verify_signature(payload + b" ", signature, "webhook-secret"))
        self.assertFalse(
            _verify_signature(payload, _signature(payload, "webhook-secret", 1), "webhook-secret")
        )

    def test_verified_active_subscription_updates_server_metadata(self):
        event = {
            "type": "customer.subscription.updated",
            "data": {
                "object": {
                    "id": "sub_123",
                    "customer": "cus_123",
                    "status": "active",
                    "current_period_end": 2000000000,
                    "metadata": {"user_id": "user-123"},
                }
            },
        }
        payload = json.dumps(event).encode()
        signature = _signature(payload, "webhook-secret")
        body_sent = False

        async def receive():
            nonlocal body_sent
            if not body_sent:
                body_sent = True
                return {"type": "http.request", "body": payload, "more_body": False}
            return {"type": "http.disconnect"}

        request = Request(
            {"type": "http", "method": "POST", "headers": []},
            receive=receive,
        )
        http = FakeHttp()
        result = asyncio.run(
            stripe_webhook(request, stripe_signature=signature, http=http)
        )

        self.assertTrue(result["received"])
        self.assertEqual(len(http.puts), 1)
        update = http.puts[0][1]["json"]["app_metadata"]
        self.assertEqual(update["unrelated"], "preserve-me")
        self.assertEqual(update["subscription_tier"], "pro")
        self.assertEqual(update["stripe_subscription_id"], "sub_123")

    def test_older_subscription_events_cannot_overwrite_newer_entitlement(self):
        async def update():
            from billing_router import _set_subscription_metadata

            http = FakeHttp()
            http.admin_metadata["stripe_event_created"] = 20
            await _set_subscription_metadata(
                http,
                "user-123",
                {"subscription_tier": "free", "stripe_event_created": 10},
            )
            return http

        http = asyncio.run(update())
        self.assertEqual(http.puts, [])

    def test_unverified_webhook_does_not_update_entitlements(self):
        async def receive():
            return {"type": "http.request", "body": b"{}", "more_body": False}

        request = Request(
            {"type": "http", "method": "POST", "headers": []},
            receive=receive,
        )
        http = FakeHttp()

        with self.assertRaises(HTTPException) as error:
            asyncio.run(stripe_webhook(request, stripe_signature="invalid", http=http))

        self.assertEqual(error.exception.status_code, 400)
        self.assertEqual(http.puts, [])


if __name__ == "__main__":
    unittest.main()
