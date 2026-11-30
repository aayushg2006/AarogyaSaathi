import logging
import uuid
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from . import __version__
from .config import get_settings
from .routes import (
    actions,
    caregivers,
    chat,
    documents,
    facilities,
    health,
    journeys,
    notifications,
    places,
    prescriptions,
    reminders,
    voice,
)
from .services.supabase_rest import close_shared_client

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")

settings = get_settings()


@asynccontextmanager
async def lifespan(_: FastAPI):
    yield
    await close_shared_client()


app = FastAPI(title="Aarogya-Saathi API", version=__version__, lifespan=lifespan)

if settings.cors_origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_methods=["*"],
        allow_headers=["*"],
    )


@app.middleware("http")
async def request_id(request: Request, call_next):
    rid = request.headers.get("x-request-id") or uuid.uuid4().hex[:12]
    request.state.request_id = rid
    response = await call_next(request)
    response.headers["x-request-id"] = rid
    return response


@app.exception_handler(HTTPException)
async def http_error(request: Request, exc: HTTPException):
    """Stable error shape: {error: {code, message, request_id}}."""
    code = exc.detail if isinstance(exc.detail, str) else "error"
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "error": {
                "code": code,
                "message": code.replace("_", " "),
                "request_id": getattr(request.state, "request_id", None),
            }
        },
    )


app.include_router(health.router)
app.include_router(voice.router)
app.include_router(facilities.router)
app.include_router(chat.router)
app.include_router(actions.router)
app.include_router(prescriptions.router)
app.include_router(journeys.router)
app.include_router(places.router)
app.include_router(reminders.router)
app.include_router(documents.router)
app.include_router(caregivers.router)
app.include_router(notifications.router)
