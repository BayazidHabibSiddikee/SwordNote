"""Safe symbolic equation solving and Pro access tests."""

import asyncio
import unittest
from unittest.mock import patch

from fastapi import HTTPException

from math_solver_router import MathSolveRequest, _solve, solve_equation


class MathSolverTests(unittest.TestCase):
    def test_solves_linear_equation_with_implicit_multiplication(self):
        result = _solve("2x + 3 = 7", None)

        self.assertEqual(result.variable, "x")
        self.assertEqual(result.solutions, ["2"])
        self.assertEqual(result.result, "x = 2")

    def test_solves_latex_style_polynomial(self):
        result = _solve(r"x^{2} = 9", "x")

        self.assertEqual(result.solutions, ["-3", "3"])

    def test_reports_no_real_solutions(self):
        result = _solve("x^2 + 1 = 0", None)

        self.assertEqual(result.solutions, [])
        self.assertEqual(result.result, "No real solutions")

    def test_rejects_python_calls_and_private_names(self):
        for equation in ("__import__('os')", "x.__class__ = 1"):
            with self.subTest(equation=equation):
                with self.assertRaises(HTTPException) as error:
                    _solve(equation, None)
                self.assertEqual(error.exception.status_code, 422)

    def test_rejects_equations_with_multiple_equal_signs(self):
        with self.assertRaises(HTTPException) as error:
            _solve("x = 1 = 2", None)

        self.assertEqual(error.exception.status_code, 422)

    def test_rejects_symbolic_exponents(self):
        with self.assertRaises(HTTPException) as error:
            _solve("x^x = 2", None)

        self.assertEqual(error.exception.status_code, 422)

    def test_requires_pro_authentication_before_solving(self):
        class NeverUsedHttp:
            pass

        with self.assertRaises(HTTPException) as error:
            asyncio.run(
                solve_equation(
                    MathSolveRequest(equation="x = 2"),
                    authorization=None,
                    http=NeverUsedHttp(),
                )
            )

        self.assertEqual(error.exception.status_code, 401)

    def test_validates_pro_entitlement_before_solving(self):
        async def reject_free_user(authorization, http):
            raise HTTPException(status_code=403, detail="Pro subscription required")

        with patch("math_solver_router._authenticated_pro_user", reject_free_user):
            with self.assertRaises(HTTPException) as error:
                asyncio.run(
                    solve_equation(
                        MathSolveRequest(equation="x = 2"),
                        authorization="Bearer free-user-token",
                        http=object(),
                    )
                )

        self.assertEqual(error.exception.status_code, 403)


if __name__ == "__main__":
    unittest.main()
