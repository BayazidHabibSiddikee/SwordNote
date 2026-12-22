"""FastAPI server for Phase 2: multi-view drawing photos -> CadQuery code.

Endpoints:
  GET  /health              liveness + model status
  POST /load                download + warm Qwen3-VL-2B (idempotent)
  POST /generate            multipart images (1-8 views) -> CadQuery code
  POST /generate-b64        JSON with base64 images (easier from Flutter)
  POST /execute             Pro-only CadQuery expression validation
  POST /export-step         Pro-only CadQuery execution -> STEP artifact

Run:
  pip install -r requirements.txt
  MOCK_MODE=1 uvicorn app:app --port 18765     # no weights, instant
  uvicorn app:app --port 18765                 # real weights (~4.2GB dl)
"""

from __future__ import annotations

import base64
import ast
import io
import os
import subprocess
import sys
import tempfile
from typing import Annotated

import httpx
from fastapi import Depends, FastAPI, File, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from mathpix_router import router as mathpix_router
from billing_router import router as billing_router
from ai_router import router as ai_router
from math_solver_router import router as math_solver_router
from mathpix_router import get_http_client, _authenticated_pro_user

from zero_to_cad import (
    ENGINE,
    MODEL_ID,
    MOCK_MODE,
    USER_TEXT,
    VIEW_LABELS,
    pil_from_bytes,
    pick_device,
    recommended_threads,
)

MAX_IMAGES = 8
MAX_BYTES = 10 * 1024 * 1024
MAX_STEP_BYTES = 20 * 1024 * 1024
_CAD_METHODS = {
    "box", "circle", "rect", "polygon", "polyline", "lineTo", "moveTo",
    "close", "extrude", "revolve", "sweep", "loft", "hole", "cboreHole",
    "cskHole", "faces", "edges", "vertices", "workplane", "center",
    "transformed", "rotate", "translate", "mirror", "union", "cut",
    "intersect", "combine", "fillet", "chamfer", "shell", "thicken",
    "add", "val", "vals", "solids", "wires",
}


def _validate_cad_code(code: str) -> None:
    """Restrict model output to CadQuery construction expressions."""
    try:
        tree = ast.parse(code)
    except SyntaxError as error:
        raise HTTPException(status_code=422, detail="Generated CadQuery has invalid syntax") from error
    allowed_nodes = {
        ast.Module, ast.Import, ast.alias, ast.Assign, ast.Expr, ast.Name,
        ast.Attribute, ast.Call, ast.Constant, ast.keyword, ast.Load, ast.Store,
        ast.BinOp, ast.UnaryOp, ast.Add, ast.Sub, ast.Mult, ast.Div, ast.Pow,
        ast.USub, ast.UAdd, ast.Tuple, ast.List,
    }
    for node in ast.walk(tree):
        if type(node) not in allowed_nodes:
            raise HTTPException(status_code=422, detail="Generated CAD code contains unsupported operations")
        if isinstance(node, ast.Import):
            if len(node.names) != 1 or node.names[0].name != "cadquery" or node.names[0].asname != "cq":
                raise HTTPException(status_code=422, detail="Only `import cadquery as cq` is allowed")
        elif isinstance(node, ast.Assign):
            if len(node.targets) != 1 or not isinstance(node.targets[0], ast.Name) or node.targets[0].id != "result":
                raise HTTPException(status_code=422, detail="CAD code can only assign the final `result`")
        elif isinstance(node, ast.Name) and node.id not in {"cq", "result"}:
            raise HTTPException(status_code=422, detail="Generated CAD code references an unsupported name")
        elif isinstance(node, ast.Attribute):
            if node.attr.startswith("_"):
                raise HTTPException(status_code=422, detail="Private Python attributes are not allowed")
            if isinstance(node.value, ast.Name) and node.value.id == "cq":
                if node.attr not in {"Workplane", "Vector"}:
                    raise HTTPException(status_code=422, detail="Unsupported CadQuery constructor")
            elif node.attr not in _CAD_METHODS:
                raise HTTPException(status_code=422, detail="Unsupported CadQuery operation")
        elif isinstance(node, ast.Call):
            function = node.func
            if isinstance(function, ast.Name):
                raise HTTPException(status_code=422, detail="Direct function calls are not allowed")
            if not isinstance(function, ast.Attribute):
                raise HTTPException(status_code=422, detail="Unsupported CAD call")
            if isinstance(function.value, ast.Name) and function.value.id == "cq":
                if function.attr not in {"Workplane", "Vector"}:
                    raise HTTPException(status_code=422, detail="Unsupported CadQuery constructor")
            elif function.attr not in _CAD_METHODS:
                raise HTTPException(status_code=422, detail="Unsupported CadQuery operation")

app = FastAPI(title="SwordNote STEM Backend", version="0.3.0")
app.include_router(mathpix_router)
app.include_router(billing_router)
app.include_router(ai_router)
app.include_router(math_solver_router)


class GenerateB64(BaseModel):
    images: list[str] = Field(min_length=1, max_length=MAX_IMAGES)
    labels: list[str] | None = None
    prompt: str = USER_TEXT
    max_new_tokens: int = Field(default=1024, le=2048)
    temperature: float = Field(default=0.2, ge=0.0, le=1.0)


class ExecuteReq(BaseModel):
    code: str = Field(min_length=10, max_length=200_000)


async def _require_cad_pro(
    authorization: str | None,
    http: httpx.AsyncClient,
) -> None:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Bearer token required")
    await _authenticated_pro_user(authorization, http)


@app.get("/health")
def health():
    return {
        "ok": True,
        "model": MODEL_ID,
        "mock": MOCK_MODE,
        "ready": ENGINE.is_ready(),
        "device": pick_device(),
        "threads": recommended_threads(),
        "max_views": MAX_IMAGES,
    }


@app.post("/load")
async def load(
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    await _require_cad_pro(authorization, http)
    try:
        device = ENGINE.load()
        return {"ok": True, "ready": ENGINE.is_ready(), "device": device,
                "model": MODEL_ID, "mock": MOCK_MODE}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"load failed: {e}")


def _ordered(images: list, labels: list[str] | None):
    if not labels or len(labels) != len(images):
        return images
    order = {name: i for i, name in enumerate(VIEW_LABELS)}
    paired = sorted(zip(labels, images),
                    key=lambda p: order.get(str(p[0]).lower(), 99))
    return [img for _, img in paired]


def _decode_uploads(files: list[UploadFile]):
    if not files:
        raise HTTPException(status_code=400, detail="attach 1-8 view images")
    if len(files) > MAX_IMAGES:
        raise HTTPException(status_code=400, detail="at most 8 views supported")
    images = []
    for f in files:
        data = f.file.read()
        if len(data) > MAX_BYTES:
            raise HTTPException(status_code=413, detail=f"{f.filename}: >10MB")
        try:
            images.append(pil_from_bytes(data))
        except Exception:
            raise HTTPException(status_code=400, detail=f"{f.filename}: not an image")
    return images


@app.post("/generate")
async def generate(
    files: list[UploadFile] = File(...), prompt: str = USER_TEXT,
    max_new_tokens: int = 1024, temperature: float = 0.2,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    await _require_cad_pro(authorization, http)
    images = _decode_uploads(files)
    try:
        out = ENGINE.generate(images, user_text=prompt,
                              max_new_tokens=max_new_tokens, temperature=temperature)
    except (ValueError, TimeoutError, RuntimeError) as e:
        raise HTTPException(status_code=409 if isinstance(e, TimeoutError) else 400,
                            detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"generation failed: {e}")
    return JSONResponse({"ok": True, "code": out["code"], "mock": out["mock"],
                         "views": len(images)})


@app.post("/generate-b64")
async def generate_b64(
    req: GenerateB64,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    await _require_cad_pro(authorization, http)
    images = []
    for i, b64 in enumerate(req.images):
        try:
            images.append(pil_from_bytes(base64.b64decode(b64)))
        except Exception:
            raise HTTPException(status_code=400, detail=f"image {i}: bad base64/image")
    images = _ordered(images, req.labels)
    try:
        out = ENGINE.generate(images, user_text=req.prompt,
                              max_new_tokens=req.max_new_tokens,
                              temperature=req.temperature)
    except (ValueError, TimeoutError, RuntimeError) as e:
        raise HTTPException(status_code=409 if isinstance(e, TimeoutError) else 400,
                            detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"generation failed: {e}")
    return {"ok": True, "code": out["code"], "mock": out["mock"], "views": len(images)}


@app.post("/execute")
async def execute(
    req: ExecuteReq,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    """Validate generated CadQuery construction code with the restricted runner."""
    await _require_cad_pro(authorization, http)
    _validate_cad_code(req.code)
    runner = (
        "import sys, traceback\n"
        "ns = {}\n"
        "try:\n"
        "    exec(open(sys.argv[1]).read(), {'__name__': '__exec__'}, ns)\n"
        "    result = ns.get('result', None)\n"
        "    print('EXEC_OK result=%s' % type(result).__name__)\n"
        "except Exception:\n"
        "    traceback.print_exc()\n"
        "    print('EXEC_FAIL')\n"
    )
    with tempfile.TemporaryDirectory() as d:
        code_path = os.path.join(d, "code.py")
        with open(code_path, "w") as f:
            f.write(req.code)
        try:
            p = subprocess.run([sys.executable, "-c", runner, code_path],
                               capture_output=True, text=True, timeout=120)
        except subprocess.TimeoutExpired:
            raise HTTPException(status_code=504, detail="execution timed out (120s)")
        ok = "EXEC_OK" in p.stdout
        return {"ok": ok, "stdout": p.stdout[-4000:], "stderr": p.stderr[-4000:]}


@app.post("/export-step")
async def export_step(
    req: ExecuteReq,
    authorization: Annotated[str | None, Header()] = None,
    http: httpx.AsyncClient = Depends(get_http_client),
):
    """Run generated CadQuery and return a valid STEP artifact for Pro users."""
    await _require_cad_pro(authorization, http)
    _validate_cad_code(req.code)
    runner = (
        "import sys, traceback\n"
        "import cadquery as cq\n"
        "ns = {}\n"
        "try:\n"
        "    exec(open(sys.argv[1]).read(), {'__name__': '__exec__'}, ns)\n"
        "    result = ns.get('result')\n"
        "    if not isinstance(result, (cq.Workplane, cq.Shape)):\n"
        "        raise TypeError('CadQuery code must set result to a Workplane or Shape')\n"
        "    cq.exporters.export(result, sys.argv[2], exportType='STEP')\n"
        "    print('EXPORT_OK')\n"
        "except Exception:\n"
        "    traceback.print_exc()\n"
        "    print('EXPORT_FAIL')\n"
    )
    with tempfile.TemporaryDirectory() as directory:
        code_path = os.path.join(directory, "model.py")
        step_path = os.path.join(directory, "model.step")
        with open(code_path, "w", encoding="utf-8") as source:
            source.write(req.code)
        try:
            process = subprocess.run(
                [sys.executable, "-I", "-c", runner, code_path, step_path],
                capture_output=True, text=True, timeout=120,
                cwd=directory,
                env={"PATH": os.environ.get("PATH", ""), "PYTHONNOUSERSITE": "1"},
            )
        except subprocess.TimeoutExpired as error:
            raise HTTPException(status_code=504, detail="STEP export timed out") from error
        if process.returncode != 0 or "EXPORT_OK" not in process.stdout:
            detail = process.stderr[-1000:] or "CadQuery could not export the model"
            raise HTTPException(status_code=422, detail=detail)
        try:
            with open(step_path, "rb") as artifact:
                data = artifact.read(MAX_STEP_BYTES + 1)
        except OSError as error:
            raise HTTPException(status_code=502, detail="STEP artifact was not created") from error
        if len(data) > MAX_STEP_BYTES:
            raise HTTPException(status_code=413, detail="STEP artifact exceeds 20 MB")
        if not data.startswith(b"ISO-10303-21;") or not data.rstrip().endswith(b"END-ISO-10303-21;"):
            raise HTTPException(status_code=502, detail="CadQuery returned an invalid STEP file")
    return Response(
        content=data,
        media_type="model/step",
        headers={"Content-Disposition": 'attachment; filename="swordnote-model.step"'},
    )
