"""Unit tests for the authenticated Mathpix proxy without external services."""

import asyncio
import base64
import unittest
from unittest.mock import patch

from fastapi import HTTPException

from mathpix_router import MathRecognitionRequest, recognize_math, recognize_molecule


class FakeResponse:
    def __init__(self, status_code, body):
        self.status_code = status_code
        self._body = body

    def json(self):
        return self._body


class FakeHttp:
    def __init__(self, user_response, math_response=None):
        self.user_response = user_response
        self.math_response = math_response or FakeResponse(200, {"latex_styled": "x^2"})
        self.get_calls = []
        self.post_calls = []

    async def get(self, url, headers):
        self.get_calls.append((url, headers))
        return self.user_response

    async def post(self, url, headers, json):
        self.post_calls.append((url, headers, json))
        return self.math_response


class MathpixProxyTests(unittest.TestCase):
    def setUp(self):
        self.png = b"\x89PNG\r\n\x1a\n" + b"image-bytes"
        self.payload = MathRecognitionRequest(image_base64=base64.b64encode(self.png).decode())
        self.environment = patch.dict(
            "os.environ",
            {
                "SUPABASE_URL": "https://project.example",
                "SUPABASE_PUBLISHABLE_KEY": "public-key",
                "MATHPIX_APP_ID": "server-app-id",
                "MATHPIX_APP_KEY": "server-only-key",
            },
            clear=False,
        )
        self.environment.start()
        self.addCleanup(self.environment.stop)

    def run_request(self, http, authorization="Bearer user-token", payload=None):
        return asyncio.run(
            recognize_math(payload or self.payload, authorization=authorization, http=http)
        )

    def test_validates_user_and_calls_mathpix_with_server_credentials(self):
        http = FakeHttp(FakeResponse(200, {"app_metadata": {"subscription_tier": "pro"}}))

        result = self.run_request(http)

        self.assertEqual(result.latex, "x^2")
        self.assertEqual(http.get_calls[0][0], "https://project.example/auth/v1/user")
        self.assertEqual(http.get_calls[0][1]["Authorization"], "Bearer user-token")
        self.assertEqual(http.get_calls[0][1]["apikey"], "public-key")
        self.assertEqual(http.post_calls[0][1]["app_id"], "server-app-id")
        self.assertEqual(http.post_calls[0][1]["app_key"], "server-only-key")
        self.assertTrue(http.post_calls[0][2]["src"].startswith("data:image/png;base64,"))

    def test_rejects_free_user_before_paid_request(self):
        http = FakeHttp(FakeResponse(200, {"app_metadata": {"subscription_tier": "free"}}))

        with self.assertRaises(HTTPException) as error:
            self.run_request(http)

        self.assertEqual(error.exception.status_code, 403)
        self.assertEqual(http.post_calls, [])

    def test_rejects_missing_authentication(self):
        http = FakeHttp(FakeResponse(200, {"app_metadata": {"subscription_tier": "pro"}}))

        with self.assertRaises(HTTPException) as error:
            self.run_request(http, authorization=None)

        self.assertEqual(error.exception.status_code, 401)
        self.assertEqual(http.get_calls, [])

    def test_rejects_expired_pro_entitlement(self):
        http = FakeHttp(
            FakeResponse(
                200,
                {
                    "app_metadata": {
                        "subscription_tier": "pro",
                        "subscription_expires_at": "2020-01-01T00:00:00Z",
                    }
                },
            )
        )

        with self.assertRaises(HTTPException) as error:
            self.run_request(http)

        self.assertEqual(error.exception.status_code, 403)
        self.assertEqual(http.post_calls, [])

    def test_recognizes_chemical_diagram_as_smiles(self):
        http = FakeHttp(
            FakeResponse(200, {"app_metadata": {"subscription_tier": "pro"}}),
            FakeResponse(200, {"text": "<smiles>CCO</smiles>"}),
        )
        result = asyncio.run(
            recognize_molecule(self.payload, authorization="Bearer user-token", http=http)
        )
        self.assertEqual(result.smiles, "CCO")
        self.assertTrue(http.post_calls[0][2]["include_smiles"])

    def test_rejects_molecule_recognition_for_free_user(self):
        http = FakeHttp(FakeResponse(200, {"app_metadata": {"subscription_tier": "free"}}))
        with self.assertRaises(HTTPException) as error:
            asyncio.run(
                recognize_molecule(self.payload, authorization="Bearer user-token", http=http)
            )
        self.assertEqual(error.exception.status_code, 403)
        self.assertEqual(http.post_calls, [])


if __name__ == "__main__":
    unittest.main()
