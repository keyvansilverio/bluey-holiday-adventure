import secrets
import uuid
from datetime import UTC, datetime, timedelta
from typing import Any

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.models import DeviceLink, FamilyProfile

# Ambiguity-free uppercase alphabet for child/parent readable codes like BLUEY-7K2M
_CODE_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
_bearer_scheme = HTTPBearer(auto_error=False)


def generate_family_code() -> str:
    """Generate a short, human-readable family pairing code (e.g. BLUEY-7K2M)."""
    suffix = "".join(secrets.choice(_CODE_ALPHABET) for _ in range(4))
    return f"BLUEY-{suffix}"


def normalize_family_code(code: str) -> str:
    """Normalize user-entered family codes for case-insensitive lookup."""
    return code.strip().upper()


def create_access_token(
    profile_id: str,
    device_id: str,
    expires_delta: timedelta | None = None,
) -> str:
    """Create a signed HS256/384/512 JWT with standard claims (iss, aud, jti, iat, nbf, exp)."""
    settings = get_settings()
    now = datetime.now(UTC)
    exp = now + (expires_delta or timedelta(minutes=settings.jwt_expire_minutes))
    payload: dict[str, Any] = {
        "sub": profile_id,
        "device_id": device_id,
        "iss": settings.jwt_issuer,
        "aud": settings.jwt_audience,
        "jti": str(uuid.uuid4()),
        "iat": int(now.timestamp()),
        "nbf": int(now.timestamp()),
        "exp": int(exp.timestamp()),
    }
    return jwt.encode(payload, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)


def decode_access_token(token: str) -> dict[str, Any]:
    """Decode and strictly validate JWT signature, algorithm, iss, aud, and expiration."""
    settings = get_settings()
    try:
        return jwt.decode(
            token,
            settings.jwt_secret_key,
            algorithms=[settings.jwt_algorithm],
            issuer=settings.jwt_issuer,
            audience=settings.jwt_audience,
            options={
                "require": ["sub", "device_id", "iss", "aud", "jti", "iat", "nbf", "exp"],
            },
        )
    except jwt.PyJWTError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired access token",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


def get_current_profile(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer_scheme),
    db: Session = Depends(get_db),
) -> FamilyProfile:
    """FastAPI dependency returning the authenticated FamilyProfile and verifying device link."""
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Bearer token",
            headers={"WWW-Authenticate": "Bearer"},
        )
    claims = decode_access_token(credentials.credentials)
    profile_id = claims.get("sub")
    device_id = claims.get("device_id")
    if not isinstance(profile_id, str) or not isinstance(device_id, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token claims",
            headers={"WWW-Authenticate": "Bearer"},
        )

    profile = db.get(FamilyProfile, profile_id)
    device = db.get(DeviceLink, device_id)
    if profile is None or device is None or device.profile_id != profile.id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Profile or device authorization revoked",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return profile
