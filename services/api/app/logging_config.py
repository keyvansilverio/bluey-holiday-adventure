"""Structured JSON logging with per-request correlation ID context."""

import json
import logging
import sys
from contextvars import ContextVar, Token
from datetime import UTC, datetime

_correlation_id_ctx: ContextVar[str | None] = ContextVar("correlation_id", default=None)


def set_correlation_id(correlation_id: str | None) -> Token[str | None]:
    """Bind correlation_id to the current async/thread context."""
    return _correlation_id_ctx.set(correlation_id)


def get_correlation_id() -> str | None:
    """Return the active correlation_id from context."""
    return _correlation_id_ctx.get()


def reset_correlation_id(token: Token[str | None]) -> None:
    """Restore previous correlation_id context."""
    _correlation_id_ctx.reset(token)


class JsonFormatter(logging.Formatter):
    """Format log records as single-line JSON for OCI observability."""

    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, object] = {
            "timestamp": datetime.now(UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
        }
        cid = getattr(record, "correlation_id", None) or get_correlation_id()
        if cid:
            payload["correlation_id"] = cid
        if record.exc_info:
            payload["exception"] = self.formatException(record.exc_info)
        return json.dumps(payload, ensure_ascii=False)


def configure_logging(level: str = "INFO") -> None:
    """Configure root logger to emit structured JSON to stdout."""
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    root.handlers = [handler]
    root.setLevel(level.upper())
