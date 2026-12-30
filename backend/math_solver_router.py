"""Authenticated Pro-only symbolic equation solving with a restricted parser."""

from __future__ import annotations

import ast
import re
from typing import Annotated

import httpx
import sympy as sp
from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import BaseModel, Field

from optional_services import authenticated_pro_user, get_http_client

router = APIRouter()
MAX_EQUATION_LENGTH = 300
MAX_AST_NODES = 64
_FUNCTIONS = {
    "sin": sp.sin,
    "cos": sp.cos,
    "tan": sp.tan,
    "sqrt": sp.sqrt,
    "log": sp.log,
    "ln": sp.log,
    "exp": sp.exp,
}


class MathSolveRequest(BaseModel):
    equation: str = Field(min_length=1, max_length=MAX_EQUATION_LENGTH)
    variable: str | None = Field(default=None, min_length=1, max_length=16)


class MathSolveResponse(BaseModel):
    equation: str
    variable: str
    solutions: list[str]
    result: str


def _normalize_side(text: str) -> str:
    value = (
        text.strip()
        .replace(r"\left", "")
        .replace(r"\right", "")
        .replace(r"\,", "")
        .replace(r"\cdot", "*")
        .replace(r"\times", "*")
        .replace("×", "*")
        .replace("⋅", "*")
        .replace("÷", "/")
        .replace("−", "-")
        .replace("–", "-")
        .replace(r"\pi", "pi")
    )
    value = re.sub(r"\\(sin|cos|tan|sqrt|log|ln|exp)\b", r"\1", value)
    value = re.sub(r"\\sqrt\{([^{}]*)\}", r"sqrt(\1)", value)
    fraction = re.compile(r"\\frac\{([^{}]*)\}\{([^{}]*)\}")
    while fraction.search(value):
        value = fraction.sub(r"((\1)/(\2))", value)
    value = re.sub(r"\^\{([^{}]*)\}", r"**(\1)", value)
    value = value.replace("^", "**").replace("{", "(").replace("}", ")")
    value = re.sub(r"(?<=\d)\s*(?=[A-Za-z(])", "*", value)
    value = re.sub(r"(?<=[A-Za-z])\s*(?=\d+$)", "**", value)
    value = re.sub(r"(?<=[A-Za-z)])\s*(?=\()", "*", value)
    value = re.sub(r"(?<=\))\s*(?=[A-Za-z])", "*", value)
    return value


def _safe_expression(source: str) -> tuple[sp.Expr, set[sp.Symbol]]:
    try:
        tree = ast.parse(source, mode="eval")
    except SyntaxError as error:
        raise HTTPException(status_code=422, detail="Equation syntax is not supported") from error
    nodes = list(ast.walk(tree))
    if len(nodes) > MAX_AST_NODES:
        raise HTTPException(status_code=422, detail="Equation is too complex")
    symbols: dict[str, sp.Symbol] = {}

    def build(node: ast.AST) -> sp.Expr:
        if isinstance(node, ast.Constant) and type(node.value) in (int, float):
            return sp.Integer(node.value) if isinstance(node.value, int) else sp.Float(node.value)
        if isinstance(node, ast.Name):
            if node.id in _FUNCTIONS:
                raise HTTPException(status_code=422, detail="A math function needs an argument")
            if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,15}", node.id):
                raise HTTPException(status_code=422, detail="Unsupported variable name")
            return symbols.setdefault(node.id, sp.Symbol(node.id, real=True))
        if isinstance(node, ast.BinOp) and type(node.op) in {
            ast.Add, ast.Sub, ast.Mult, ast.Div, ast.Pow,
        }:
            left, right = build(node.left), build(node.right)
            if isinstance(node.op, ast.Add):
                return left + right
            if isinstance(node.op, ast.Sub):
                return left - right
            if isinstance(node.op, ast.Mult):
                return left * right
            if isinstance(node.op, ast.Div):
                return left / right
            if not right.is_number or right.is_real is False or abs(float(right)) > 12:
                raise HTTPException(
                    status_code=422,
                    detail="Exponents must be numeric and no larger than 12 in magnitude",
                )
            return left**right
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.UAdd, ast.USub)):
            value = build(node.operand)
            return value if isinstance(node.op, ast.UAdd) else -value
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            function = _FUNCTIONS.get(node.func.id)
            if function is None or len(node.args) != 1 or node.keywords:
                raise HTTPException(status_code=422, detail="Unsupported math function call")
            return function(build(node.args[0]))
        raise HTTPException(status_code=422, detail="Equation contains unsupported operations")

    return build(tree.body), set(symbols.values())


def _solve(equation: str, variable_name: str | None) -> MathSolveResponse:
    if len(equation) > MAX_EQUATION_LENGTH:
        raise HTTPException(status_code=422, detail="Equation is too long")
    if "=" in equation and equation.count("=") != 1:
        raise HTTPException(status_code=422, detail="Enter one equation at a time")
    sides = equation.split("=", 1) if "=" in equation else [equation, "0"]
    left, left_symbols = _safe_expression(_normalize_side(sides[0]))
    right, right_symbols = _safe_expression(_normalize_side(sides[1]))
    symbols = left_symbols | right_symbols
    if not symbols:
        raise HTTPException(status_code=422, detail="Equation must contain a variable")
    if variable_name is None:
        variable = next((symbol for symbol in symbols if symbol.name == "x"), None)
        variable = variable or sorted(symbols, key=lambda symbol: symbol.name)[0]
    else:
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,15}", variable_name):
            raise HTTPException(status_code=422, detail="Unsupported variable name")
        variable = next((symbol for symbol in symbols if symbol.name == variable_name), None)
        if variable is None:
            raise HTTPException(status_code=422, detail="Requested variable is not in the equation")
    try:
        solution_set = sp.solveset(left - right, variable, domain=sp.S.Reals)
    except (NotImplementedError, ValueError, TypeError, RecursionError) as error:
        raise HTTPException(status_code=422, detail="Could not solve this equation") from error
    if solution_set is sp.EmptySet:
        solutions = []
        result = "No real solutions"
    elif isinstance(solution_set, sp.FiniteSet):
        solutions = [sp.sstr(value) for value in sorted(solution_set, key=sp.default_sort_key)]
        result = ", ".join(f"{variable} = {value}" for value in solutions) or "No real solutions"
    else:
        solutions = []
        result = f"{variable} ∈ {sp.sstr(solution_set)}"
    return MathSolveResponse(
        equation=f"{sp.sstr(left)} = {sp.sstr(right)}",
        variable=str(variable),
        solutions=solutions,
        result=result,
    )


@router.post("/math/solve", response_model=MathSolveResponse)
async def solve_equation(
    request: MathSolveRequest,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    await authenticated_pro_user(authorization, http)
    return _solve(request.equation, request.variable)
