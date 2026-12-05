from datetime import datetime, timedelta, timezone
import secrets

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import jwt
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.models import FamilyProfile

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


def create_access_token(profile_id: str, device_id: str) -> str:
    """Create a signed HS256 JWT containing profile_id and device_id claims."""
    settings = get_settings()
    now = datetime.now(timezone.utc)
    payload = {
        "sub": profile_id,
        "device_id": device_id,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(minutes=settings.jwt_expire_minutes)).timestamp()),
    }
    return jwt.encode(payload, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)


def decode_access_token(token: str) -> dict:
    """Decode and validate a signed JWT token."""
    settings = get_settings()
    try:
        return jwt.decode(
            token,
            settings.jwt_secret_key,
            algorithms=[settings.jwt_algorithm],
            options={"require": ["sub", "exp"]},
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
    """FastAPI dependency returning the authenticated FamilyProfile."""
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Bearer token",
            headers={"WWW-Authenticate": "Bearer"},
        )
    claims = decode_access_token(credentials.credentials)
    profile_id = claims.get("sub")
    profile = db.get(FamilyProfile, profile_id)
    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Profile not found",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return profile
