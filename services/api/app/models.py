from datetime import datetime, timezone
from uuid import uuid4

from sqlalchemy import DateTime, ForeignKey, Integer, JSON, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def utc_now() -> datetime:
    """Return timezone-aware UTC timestamp."""
    return datetime.now(timezone.utc)


def default_save_payload_dict() -> dict:
    """Return the initial SavePayload matching Godot GameState defaults."""
    return {
        "language": "pt-BR",
        "active_character": "bluey",
        "equipped_hats": {
            "bluey": "none",
            "bingo": "none",
            "bandit": "none",
            "chilli": "none",
        },
        "unlocked_locations": ["heeler_house", "backyard"],
        "map_pieces": [],
        "completed_episodes": [],
        "unlocked_minigames": [],
        "collectibles": {},
        "unlocked_stickers": [],
        "minigame_high_scores": {
            "keepy_uppy": 0,
            "ground_is_lava": 0,
            "chattermax_chase": 0,
            "magic_xylophone": 0,
        },
    }


class FamilyProfile(Base):
    """A family profile identified by a short shareable family code (e.g. BLUEY-7K2M)."""

    __tablename__ = "family_profiles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid4()))
    family_code: Mapped[str] = mapped_column(String(24), unique=True, index=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utc_now, nullable=False)

    devices: Mapped[list["DeviceLink"]] = relationship(
        back_populates="profile",
        cascade="all, delete-orphan",
    )
    save_state: Mapped["SaveState | None"] = relationship(
        back_populates="profile",
        cascade="all, delete-orphan",
        uselist=False,
    )


class DeviceLink(Base):
    """Associates an Android/desktop device_id to a FamilyProfile."""

    __tablename__ = "device_links"

    device_id: Mapped[str] = mapped_column(String(128), primary_key=True)
    platform: Mapped[str] = mapped_column(String(32), default="android", nullable=False)
    profile_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("family_profiles.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utc_now, nullable=False)
    last_seen_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utc_now, onupdate=utc_now, nullable=False
    )

    profile: Mapped["FamilyProfile"] = relationship(back_populates="devices")


class SaveState(Base):
    """Versioned cloud save payload belonging to a FamilyProfile."""

    __tablename__ = "save_states"

    profile_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("family_profiles.id", ondelete="CASCADE"),
        primary_key=True,
    )
    version: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    payload: Mapped[dict] = mapped_column(JSON, default=default_save_payload_dict, nullable=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utc_now, onupdate=utc_now, nullable=False
    )

    profile: Mapped["FamilyProfile"] = relationship(back_populates="save_state")
