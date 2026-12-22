"""AI tutor route tests using mocked Supabase and OpenAI HTTP calls."""

import asyncio
import unittest
from datetime import datetime, timezone
from unittest.mock import patch

from fastapi import HTTPException
import httpx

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
        self.openai_response = FakeResponse(200, {
            "output": [{"type": "message", "content": [{"type": "output_text", "text": "Use conservation of energy."}]}]
        })
        self.openai_error = None

    async def get(self, url, headers):
        return FakeResponse(200, self.user)

    async def post(self, url, headers, json):
        self.posts.append((url, headers, json))
        if url.endswith("/rpc/consume_ai_query"):
            return FakeResponse(200, {
                "allowed": True,
                "remaining": 4,
                "usage_month": datetime.now(timezone.utc).date().replace(day=1).isoformat(),
            })
        if url.endswith("/rpc/release_ai_query"):
            return FakeResponse(200, {"released": True})
        if self.openai_error is not None:
            raise self.openai_error
        return self.openai_response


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

    def test_flashcards_are_returned_as_validated_cards_and_use_the_free_budget(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        http.openai_response = FakeResponse(200, {
            "output": [{
                "type": "message",
                "content": [{
                    "type": "output_text",
                    "text": '{"flashcards": ['
                    '{"front": "What is energy?", "back": "The capacity to do work."},'
                    '{"front": "What is mass?", "back": "A measure of matter."},'
                    '{"front": "What is c?", "back": "The speed of light in vacuum."},'
                    '{"front": "What is E?", "back": "Energy."},'
                    '{"front": "What is m?", "back": "Mass."},'
                    '{"front": "What is c squared?", "back": "The speed of light squared."}'
                    ']}'
                }]
            }]
        })

        result = asyncio.run(ask_canvas(
            CanvasQuestion(
                question="",
                context="E = mc^2",
                note_title="Physics",
                mode="flashcards",
            ),
            authorization="Bearer session-token",
            http=http,
        ))

        self.assertEqual(len(result.flashcards), 6)
        self.assertEqual(result.flashcards[0].front, "What is energy?")
        self.assertEqual(result.remaining_free_queries, 4)
        self.assertIn("Create 6 concise study flashcards", http.posts[1][2]["input"])
        output_format = http.posts[1][2]["text"]["format"]
        self.assertEqual(output_format["type"], "json_schema")
        self.assertTrue(output_format["strict"])
        self.assertEqual(
            output_format["schema"]["properties"]["flashcards"]["minItems"],
            6,
        )

    def test_flashcards_require_recognized_note_content_before_budget_reservation(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})

        with self.assertRaises(HTTPException) as error:
            asyncio.run(ask_canvas(
                CanvasQuestion(question="", context="", mode="flashcards"),
                authorization="Bearer session-token",
                http=http,
            ))

        self.assertEqual(error.exception.status_code, 422)
        self.assertEqual(http.posts, [])

    def test_empty_question_is_rejected_before_budget_reservation(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})

        with self.assertRaises(HTTPException) as error:
            asyncio.run(ask_canvas(
                CanvasQuestion(question="  "),
                authorization="Bearer session-token",
                http=http,
            ))

        self.assertEqual(error.exception.status_code, 422)
        self.assertEqual(http.posts, [])

    def test_free_limit_stops_before_openai_call(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        http.post = lambda url, headers, json: asyncio.sleep(0, result=FakeResponse(200, {"allowed": False, "remaining": 0}))
        with self.assertRaises(HTTPException) as error:
            self.run_request(http)
        self.assertEqual(error.exception.status_code, 429)

    def test_failed_openai_response_releases_the_reserved_free_query(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        http.openai_response = FakeResponse(503, {})

        with self.assertRaises(HTTPException) as error:
            self.run_request(http)

        self.assertEqual(error.exception.status_code, 502)
        release_url, headers, payload = http.posts[-1]
        self.assertTrue(release_url.endswith("/rpc/release_ai_query"))
        self.assertEqual(headers["Authorization"], "Bearer server-key")
        self.assertEqual(payload["p_user_id"], "user-1")
        self.assertEqual(payload["p_usage_month"], datetime.now(timezone.utc).date().replace(day=1).isoformat())

    def test_openai_transport_error_releases_the_reserved_free_query(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "free"}})
        http.openai_error = httpx.ReadTimeout("OpenAI timed out")

        with self.assertRaises(HTTPException) as error:
            self.run_request(http)

        self.assertEqual(error.exception.status_code, 502)
        self.assertTrue(http.posts[-1][0].endswith("/rpc/release_ai_query"))

    def test_pro_failure_does_not_call_free_budget_release(self):
        http = FakeHttp({"id": "user-1", "app_metadata": {"subscription_tier": "pro"}})
        http.openai_response = FakeResponse(503, {})

        with self.assertRaises(HTTPException):
            self.run_request(http)

        self.assertEqual(len(http.posts), 1)


if __name__ == "__main__":
    unittest.main()
