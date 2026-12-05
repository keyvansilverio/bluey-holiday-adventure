from datetime import timezone

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.merge import merge_save_payloads
from app.models import FamilyProfile, SaveState, default_save_payload_dict, utc_now
from app.schemas import SavePayload, SaveResponse, SaveUpdateRequest
from app.security import get_current_profile

router = APIRouter(prefix="/v1/saves", tags=["saves"])


def _format_timestamp(dt) -> str:
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc).isoformat()


def _get_or_create_save(db: Session, profile_id: str, lock: bool = False) -> SaveState:
    stmt = select(SaveState).where(SaveState.profile_id == profile_id)
    if lock:
        stmt = stmt.with_for_update()
    save_state = db.scalar(stmt)
    if save_state is None:
        save_state = SaveState(
            profile_id=profile_id,
            version=0,
            payload=default_save_payload_dict(),
        )
        db.add(save_state)
        db.flush()
    return save_state


@router.get("/me", response_model=SaveResponse)
def get_my_save(
    profile: FamilyProfile = Depends(get_current_profile),
    db: Session = Depends(get_db),
) -> SaveResponse:
    """Fetch the current family profile's cloud save state."""
    save_state = _get_or_create_save(db, profile.id, lock=False)
    db.commit()
    return SaveResponse(
        version=save_state.version,
        updated_at=_format_timestamp(save_state.updated_at),
        payload=SavePayload.model_validate(save_state.payload),
    )


@router.put("/me", response_model=SaveResponse)
def put_my_save(
    body: SaveUpdateRequest,
    profile: FamilyProfile = Depends(get_current_profile),
    db: Session = Depends(get_db),
) -> SaveResponse:
    """
    Perform a conflict-safe monotonic merge against server state and increment version.
    Even if base_version is behind server version (multi-device offline play), no unlocked
    episodes, stickers, map pieces, collectibles, or high scores are ever lost.
    """
    save_state = _get_or_create_save(db, profile.id, lock=True)
    server_payload = SavePayload.model_validate(save_state.payload)
    merged_payload = merge_save_payloads(server_payload, body.payload)

    save_state.payload = merged_payload.model_dump(mode="json")
    save_state.version += 1
    save_state.updated_at = utc_now()
    db.commit()
    db.refresh(save_state)

    return SaveResponse(
        version=save_state.version,
        updated_at=_format_timestamp(save_state.updated_at),
        payload=merged_payload,
    )
