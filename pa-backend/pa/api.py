import logging
import os
import secrets
from contextlib import asynccontextmanager
from datetime import datetime
from pathlib import Path
from typing import Literal
from uuid import UUID

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

from .adapter_errors import AdapterError
from .adapters import HTTPAdapters
from .engine import Engine
from .fixtures import FixtureAdapters
from .policy import PolicyError, ROOT, strings
from .store import Store


LOG = logging.getLogger(__name__)
Environment = Literal["DEVELOPMENT", "TEST", "PRODUCTION"]
TickKind = Literal["collection", "enrichment", "research", "bridge", "publication", "feedback"]


class RunRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    request_id: UUID
    requested_at: datetime
    requested_by: str = Field(min_length=1, max_length=200)
    environment: Environment


def public_state(run):
    return strings({key: run.get(key) for key in ("run_id", "request_id", "phase", "outcome", "updated_at",
                                                  "delivery_status", "archive_status", "status")})


def create_app(engine=None, token=None):
    @asynccontextmanager
    async def lifespan(application):
        key = token or os.environ.get("PA_API_TOKEN", "")
        if len(key) < 24:
            raise RuntimeError("PA_API_TOKEN must contain at least 24 characters")
        application.state.api_key = key
        if engine is not None:
            application.state.engine = engine
            yield
            return
        dsn = os.environ.get("PA_DATABASE_URL")
        if not dsn:
            raise RuntimeError("PA_DATABASE_URL is required")
        environment = os.environ.get("PA_ENVIRONMENT", "DEVELOPMENT")
        fixture = os.environ.get("PA_FIXTURE_MODE", "").lower() == "true"
        archive = os.environ.get("PA_ARCHIVE_ROOT")
        if fixture and not archive:
            archive = str(ROOT / "fixture-archive")
            Path(archive).mkdir(exist_ok=True)
        adapters = FixtureAdapters(archive) if fixture else HTTPAdapters(archive_root=archive)
        application.state.engine = Engine(Store(dsn), adapters, environment, fixture)
        try:
            yield
        finally:
            adapters.close()

    application = FastAPI(title="Presidential Apparatus internal API", version="1.0.0", lifespan=lifespan,
                          docs_url=None, redoc_url=None, openapi_url=None)

    def authorized(request: Request):
        header = request.headers.get("authorization", "").encode()
        expected = f"Bearer {request.app.state.api_key}".encode()
        if not secrets.compare_digest(header, expected):
            raise HTTPException(status_code=401, detail="Unauthorized")
        return request.app.state.engine

    @application.get("/health/live")
    def live():
        return {"status": "UP"}

    @application.get("/health/ready")
    def readiness(request: Request):
        try:
            if not request.app.state.engine.store.ping():
                raise RuntimeError("Schema unavailable")
        except Exception:
            return JSONResponse({"status": "UNAVAILABLE"}, status_code=503)
        return {"status": "READY"}

    @application.get("/v1/status")
    def operational_status(service: Engine = Depends(authorized)):
        state = service.store.operational_status()
        state["active_run"] = public_state(state["active_run"]) if state["active_run"] else None
        return strings({"environment": service.environment, "fixture": service.fixture, **state})

    @application.post("/v1/runs")
    def start_run(payload: RunRequest, service: Engine = Depends(authorized)):
        if not service.fixture and os.environ.get("PA_ENABLE_DIRECT_RUNS", "").lower() != "true":
            raise HTTPException(status_code=403, detail="Run intake is configured for Base44")
        try:
            state = service.admit(payload.model_dump())
        except PolicyError as error:
            status = 503 if "configuration" in str(error).lower() else 422
            raise HTTPException(status_code=status, detail=str(error)) from None
        return JSONResponse(public_state(state), status_code=409 if state["status"] == "REJECTED" else 200)

    @application.get("/v1/runs/{run_id}")
    def get_run(run_id: UUID, service: Engine = Depends(authorized)):
        state = service.store.get_run(str(run_id))
        if state is None:
            raise HTTPException(status_code=404, detail="Unknown run")
        return public_state(state)

    @application.post("/v1/ticks/{kind}")
    def tick(kind: TickKind, service: Engine = Depends(authorized)):
        try:
            return {"kind": kind, "processed": service.tick(kind)}
        except (PolicyError, AdapterError) as error:
            LOG.warning("Tick %s is unavailable (%s)", kind, type(error).__name__)
            raise HTTPException(status_code=503, detail=str(error)) from None

    return application


app = create_app()
