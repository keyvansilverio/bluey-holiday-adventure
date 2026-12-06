from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import DeviceLink, FamilyProfile, SaveState, default_save_payload_dict, utc_now
from app.schemas import AuthResponse, GuestAuthRequest, PairAuthRequest
from app.security import (
    create_access_token,
    generate_family_code,
    get_current_profile,
    normalize_family_code,
)

router = APIRouter(prefix="/v1/auth", tags=["auth"])


def _generate_unique_family_code(db: Session) -> str:
    for _ in range(20):
        candidate = generate_family_code()
        exists = db.scalar(select(FamilyProfile.id).where(FamilyProfile.family_code == candidate))
        if exists is None:
            return candidate
    raise HTTPException(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        detail="Could not allocate unique family code",
    )


@router.post("/guest", response_model=AuthResponse)
def auth_guest(body: GuestAuthRequest, db: Session = Depends(get_db)) -> AuthResponse:
    """Create or return existing guest family profile for a device_id."""
    device = db.get(DeviceLink, body.device_id)
    if device is not None:
        device.platform = body.platform
        device.last_seen_at = utc_now()
        profile = db.get(FamilyProfile, device.profile_id)
        if profile is None:
            raise HTTPException(status_code=500, detail="Orphaned device profile")
        db.commit()
    else:
        family_code = _generate_unique_family_code(db)
        profile = FamilyProfile(family_code=family_code)
        db.add(profile)
        db.flush()

        device = DeviceLink(
            device_id=body.device_id,
            platform=body.platform,
            profile_id=profile.id,
        )
        save_state = SaveState(
            profile_id=profile.id,
            version=0,
            payload=default_save_payload_dict(),
        )
        db.add(device)
        db.add(save_state)
        db.commit()

    token = create_access_token(profile_id=profile.id, device_id=body.device_id)
    return AuthResponse(
        access_token=token,
        profile_id=profile.id,
        family_code=profile.family_code,
    )


@router.post("/pair", response_model=AuthResponse)
def auth_pair(body: PairAuthRequest, db: Session = Depends(get_db)) -> AuthResponse:
    """Link a device_id to an existing FamilyProfile using its shareable family_code."""
    normalized_code = normalize_family_code(body.family_code)
    target_profile = db.scalar(select(FamilyProfile).where(FamilyProfile.family_code == normalized_code))
    if target_profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Family code not found",
        )

    device = db.get(DeviceLink, body.device_id)
    if device is not None:
        device.profile_id = target_profile.id
        device.platform = body.platform
        device.last_seen_at = utc_now()
    else:
        device = DeviceLink(
            device_id=body.device_id,
            platform=body.platform,
            profile_id=target_profile.id,
        )
        db.add(device)

    db.commit()
    token = create_access_token(profile_id=target_profile.id, device_id=body.device_id)
    return AuthResponse(
        access_token=token,
        profile_id=target_profile.id,
        family_code=target_profile.family_code,
    )


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
def delete_my_account(
    profile: FamilyProfile = Depends(get_current_profile),
    db: Session = Depends(get_db),
) -> Response:
    """LGPD erasure: delete all linked devices, cloud save state, and family profile."""
    profile_id = profile.id
    db.execute(delete(DeviceLink).where(DeviceLink.profile_id == profile_id))
    db.execute(delete(SaveState).where(SaveState.profile_id == profile_id))
    db.execute(delete(FamilyProfile).where(FamilyProfile.id == profile_id))
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
