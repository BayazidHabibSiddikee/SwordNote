"""AI tutor route tests using mocked Supabase and OpenAI HTTP calls."""

import asyncio
import unittest
from unittest.mock import patch

from fastapi import HTTPException

from ai_router import CanvasQuestion, ask_canvas


class FakeResponse:
    def __init__(self, status_code, body):
        self.status_code = status_code
        self.body = body

    def json(self):
        return self.body


class FakeHttp:
    def __init__(self, user):
        self.user = user
        self.posts = []

    async def get(self, url, headers):
        return FakeResponse(200, self.user)

    async def post(self, url, headers, json):
        self.posts.append((url, headers, json))
        if url.endswith("/rpc/consume_ai_query"):
            return FakeResponse(200, {"allowed": True, "remaining": 4})
        return FakeResponse(200, {
            "output": [{"type": "message", "content": [{"type": "output_text", "text": "Use conservation of energy."}]}]
        })


class AiTutorTests(unittest.TestCase):
    def setUp(self):
        self.environment = patch.dict("os.environ", {
            "SUPABASE_URL": "https://project.example",
            "SUPABASE_PUBLISHABLE_KEY": "public-key",
            "SUPABASE_SERVICE_ROLE_KEY": "server-key",
            "OPENAI_API_KEY": "openai-server-key",
            "OPENAI_MODEL": "gpt-4.1-mini",
        }, clear=False)
        self.environment.start()
        self.addCleanup(self.environment.stop)

    def run_request(self, http):
        return asyncio.run(ask_canvas(
            CanvasQuestion(question="Explain this", context="E = mc^2", note_title="Physics"),
            authorization="Bearer session-token",
            http=http,
        ))

    def test_free_user_consumes_server_budget_and_gets_answer(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        result = self.run_request(http)
        self.assertEqual(result.answer, "Use conservation of energy.")
        self.assertEqual(result.remaining_free_queries, 4)
        self.assertEqual(http.posts[0][1]["Authorization"], "Bearer server-key")
        self.assertEqual(http.posts[1][1]["Authorization"], "Bearer openai-server-key")

    def test_pro_skips_free_budget_counter(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "pro"}})
        result = self.run_request(http)
        self.assertIsNone(result.remaining_free_queries)
        self.assertEqual(len(http.posts), 1)

    def test_free_limit_stops_before_openai_call(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        http.post = lambda url, headers, json: asyncio.sleep(0, result=FakeResponse(200, {"allowed": False, "remaining": 0}))
        with self.assertRaises(HTTPException) as error:
            self.run_request(http)
        self.assertEqual(error.exception.status_code, 429)


if __name__ == "__main__":
    unittest.main()
