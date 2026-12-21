"""Lightweight app for the authenticated Mathpix proxy (no model weights required)."""

from fastapi import FastAPI

from mathpix_router import router

app = FastAPI(title="SwordNote Math Recognition", version="0.1.0")
app.include_router(router)
