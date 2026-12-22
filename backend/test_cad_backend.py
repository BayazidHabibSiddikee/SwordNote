"""CAD entitlement, code validation, and STEP response tests."""

import asyncio
import subprocess
import unittest
from unittest.mock import AsyncMock, patch

from fastapi import HTTPException

from app import ExecuteReq, _require_cad_pro, _validate_cad_code, export_step


SAFE_CODE = '''"""Basic bracket."""
import cadquery as cq
result = cq.Workplane("XY").box(20, 12, 4).faces(">Z").workplane().hole(3)
'''


class CadBackendTests(unittest.TestCase):
    def test_accepts_cadquery_construction_code(self):
        _validate_cad_code(SAFE_CODE)

    def test_rejects_import_and_arbitrary_calls(self):
        for code in (
            "import os\nresult = cq.Workplane('XY')",
            "result = __import__('os').system('id')",
            "import cadquery as cq\nresult = cq.os.system('id')",
        ):
            with self.subTest(code=code), self.assertRaises(HTTPException):
                _validate_cad_code(code)

    def test_cad_routes_require_bearer_authentication(self):
        with self.assertRaises(HTTPException) as error:
            asyncio.run(_require_cad_pro(None, object()))
        self.assertEqual(error.exception.status_code, 401)

    def test_export_returns_step_attachment_after_pro_check(self):
        async def require_pro(*_args):
            return None

        def export_process(args, **_kwargs):
            with open(args[-1], "wb") as step_file:
                step_file.write(b"ISO-10303-21;\nEND-ISO-10303-21;\n")
            return subprocess.CompletedProcess(args, 0, "EXPORT_OK\n", "")

        with patch("app._require_cad_pro", new=AsyncMock(side_effect=require_pro)), patch(
            "app.subprocess.run", side_effect=export_process
        ):
            response = asyncio.run(
                export_step(ExecuteReq(code=SAFE_CODE), authorization="Bearer token", http=object())
            )

        self.assertEqual(response.media_type, "model/step")
        self.assertTrue(response.body.startswith(b"ISO-10303-21;"))


if __name__ == "__main__":
    unittest.main()
