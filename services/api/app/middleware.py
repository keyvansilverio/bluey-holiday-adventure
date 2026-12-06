"""HTTP middlewares: correlation ID, security headers, body size cap, and rate limiting."""

from __future__ import annotations

import re
import uuid

from fastapi import Request, Response
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint

from app.config import get_settings
from app.logging_config import get_correlation_id, reset_correlation_id, set_correlation_id
from app.rate_limit import rate_limiter

_VALID_CORRELATION_ID_RE = re.compile(r"^[A-Za-z0-9._-]{1,64}$")
_AUTH_RATE_LIMITED_PATHS = frozenset({"/v1/auth/guest", "/v1/auth/pair"})


def _extract_client_ip(request: Request, trust_proxy_headers: bool) -> str:
    if trust_proxy_headers:
        forwarded_for = request.headers.get("X-Forwarded-For", "")
        if forwarded_for:
            first_ip = forwarded_for.split(",")[0].strip()
            if first_ip:
                return first_ip
        real_ip = request.headers.get("X-Real-IP", "").strip()
        if real_ip:
            return real_ip
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


class CorrelationIdMiddleware(BaseHTTPMiddleware):
    """Validate/generate X-Correlation-ID and attach it to request logging context."""

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        raw_cid = request.headers.get("X-Correlation-ID") or request.headers.get("X-Request-ID") or ""
        candidate = raw_cid.strip()
        correlation_id = candidate if _VALID_CORRELATION_ID_RE.match(candidate) else str(uuid.uuid4())

        request.state.correlation_id = correlation_id
        token = set_correlation_id(correlation_id)
        try:
            response = await call_next(request)
        finally:
            reset_correlation_id(token)

        response.headers["X-Correlation-ID"] = correlation_id
        response.headers["X-Request-ID"] = correlation_id
        return response


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """Apply defensive HTTP security headers on all responses."""

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        settings = get_settings()
        response = await call_next(request)

        response.headers.setdefault("X-Content-Type-Options", "nosniff")
        response.headers.setdefault("X-Frame-Options", "DENY")
        response.headers.setdefault("Referrer-Policy", "strict-origin-when-cross-origin")
        response.headers.setdefault("Permissions-Policy", "geolocation=(), microphone=(), camera=()")
        response.headers.setdefault("Cross-Origin-Opener-Policy", "same-origin")
        response.headers.setdefault("Cross-Origin-Resource-Policy", "same-origin")

        path = request.url.path
        if path in {"/docs", "/redoc", "/openapi.json"} and settings.docs_enabled:
            response.headers.setdefault(
                "Content-Security-Policy",
                "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; "
                "script-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
            )
        else:
            response.headers.setdefault(
                "Content-Security-Policy",
                "default-src 'none'; frame-ancestors 'none'",
            )

        if path.startswith("/v1/auth"):
            response.headers["Cache-Control"] = "no-store"
            response.headers["Pragma"] = "no-cache"

        forwarded_proto = (
            request.headers.get("X-Forwarded-Proto", "").lower() if settings.trust_proxy_headers else ""
        )
        if settings.is_production or request.url.scheme == "https" or forwarded_proto == "https":
            response.headers.setdefault(
                "Strict-Transport-Security",
                "max-age=31536000; includeSubDomains",
            )

        return response


class BodySizeLimitMiddleware(BaseHTTPMiddleware):
    """Reject oversized payloads before JSON parsing (OWASP API4 mitigation)."""

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        settings = get_settings()
        max_bytes = settings.max_request_body_bytes
        cid = get_correlation_id()

        content_length = request.headers.get("Content-Length")
        if content_length is not None:
            try:
                declared_size = int(content_length)
            except ValueError:
                return JSONResponse(
                    status_code=400,
                    content={
                        "detail": "Invalid Content-Length header.",
                        "error": {
                            "code": "INVALID_CONTENT_LENGTH",
                            "message": "Invalid Content-Length header.",
                            "correlation_id": cid,
                        },
                    },
                )
            if declared_size > max_bytes:
                return JSONResponse(
                    status_code=413,
                    content={
                        "detail": "Payload exceeds maximum allowed size.",
                        "error": {
                            "code": "PAYLOAD_TOO_LARGE",
                            "message": "Payload exceeds maximum allowed size.",
                            "correlation_id": cid,
                        },
                    },
                )

        if request.method in {"POST", "PUT", "PATCH"}:
            body = await request.body()
            if len(body) > max_bytes:
                return JSONResponse(
                    status_code=413,
                    content={
                        "detail": "Payload exceeds maximum allowed size.",
                        "error": {
                            "code": "PAYLOAD_TOO_LARGE",
                            "message": "Payload exceeds maximum allowed size.",
                            "correlation_id": cid,
                        },
                    },
                )

        return await call_next(request)


class RateLimitMiddleware(BaseHTTPMiddleware):
    """Enforce per-IP rate limits on API routes, exempting health probes and OPTIONS."""

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        settings = get_settings()
        path = request.url.path
        if not settings.rate_limit_enabled or path.startswith("/health") or request.method == "OPTIONS":
            return await call_next(request)

        client_ip = _extract_client_ip(request, settings.trust_proxy_headers)
        if path in _AUTH_RATE_LIMITED_PATHS:
            limit = settings.rate_limit_auth_per_minute
            bucket_key = f"auth:{path}:{client_ip}"
        else:
            limit = settings.rate_limit_default_per_minute
            bucket_key = f"api:{client_ip}"

        result = rate_limiter.check(bucket_key, limit)
        if not result.allowed:
            cid = get_correlation_id()
            return JSONResponse(
                status_code=429,
                headers={
                    "Retry-After": str(result.retry_after_seconds),
                    "X-RateLimit-Limit": str(result.limit),
                    "X-RateLimit-Remaining": "0",
                },
                content={
                    "detail": "Too many requests. Please try again shortly.",
                    "error": {
                        "code": "RATE_LIMIT_EXCEEDED",
                        "message": "Too many requests. Please try again shortly.",
                        "correlation_id": cid,
                    },
                },
            )

        response = await call_next(request)
        response.headers.setdefault("X-RateLimit-Limit", str(result.limit))
        response.headers.setdefault("X-RateLimit-Remaining", str(result.remaining))
        return response
