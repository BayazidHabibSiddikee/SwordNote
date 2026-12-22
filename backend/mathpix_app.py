"""Lightweight app for the authenticated Mathpix proxy (no model weights required)."""

from fastapi import FastAPI

from billing_router import router as billing_router
from ai_router import router as ai_router
from math_solver_router import router as math_solver_router
from mathpix_router import router

app = FastAPI(title="SwordNote Math Recognition", version="0.1.0")
app.include_router(router)
app.include_router(billing_router)
app.include_router(ai_router)
app.include_router(math_solver_router)
