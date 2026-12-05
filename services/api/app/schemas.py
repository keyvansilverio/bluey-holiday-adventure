from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


def _default_hats() -> dict[str, str]:
    return {
        "bluey": "none",
        "bingo": "none",
        "bandit": "none",
        "chilli": "none",
    }


def _default_minigame_scores() -> dict[str, int]:
    return {
        "keepy_uppy": 0,
        "ground_is_lava": 0,
        "chattermax_chase": 0,
        "magic_xylophone": 0,
    }


class HealthResponse(BaseModel):
    status: str


class GuestAuthRequest(BaseModel):
    device_id: str = Field(..., min_length=1, max_length=128)
    platform: str = Field(default="android", min_length=1, max_length=32)


class PairAuthRequest(BaseModel):
    device_id: str = Field(..., min_length=1, max_length=128)
    family_code: str = Field(..., min_length=3, max_length=32)
    platform: str = Field(default="android", min_length=1, max_length=32)


class AuthResponse(BaseModel):
    access_token: str
    profile_id: str
    family_code: str


class SavePayload(BaseModel):
    """Cloud save structure matching Godot GameState.to_save_dict()."""

    model_config = ConfigDict(extra="ignore")

    language: Literal["pt-BR", "en-US"] = "pt-BR"
    active_character: str = "bluey"
    equipped_hats: dict[str, str] = Field(default_factory=_default_hats)
    unlocked_locations: list[str] = Field(default_factory=lambda: ["heeler_house", "backyard"])
    map_pieces: list[str] = Field(default_factory=list)
    completed_episodes: list[str] = Field(default_factory=list)
    unlocked_minigames: list[str] = Field(default_factory=list)
    collectibles: dict[str, int] = Field(default_factory=dict)
    unlocked_stickers: list[str] = Field(default_factory=list)
    minigame_high_scores: dict[str, int] = Field(default_factory=_default_minigame_scores)


class SaveUpdateRequest(BaseModel):
    base_version: int = Field(default=0, ge=0)
    payload: SavePayload


class SaveResponse(BaseModel):
    version: int
    updated_at: str
    payload: SavePayload


class EpisodeCatalogItem(BaseModel):
    id: str
    number: int
    title_pt: str
    title_en: str
    location_id: str
    unlocked_minigame: str
    map_piece_id: str | None = None
    playable: bool


class LocationCatalogItem(BaseModel):
    id: str
    name_pt: str
    name_en: str
    initially_unlocked: bool
    collectible_targets: dict[str, int]


class MinigameCatalogItem(BaseModel):
    id: str
    name_pt: str
    name_en: str
    episode_id: str


class CollectibleTypeItem(BaseModel):
    id: str
    name_pt: str
    name_en: str


class StickerCatalogItem(BaseModel):
    id: str
    name_pt: str
    name_en: str
    category: str


class HatCatalogItem(BaseModel):
    id: str
    name_pt: str
    name_en: str


class CatalogResponse(BaseModel):
    episodes: list[EpisodeCatalogItem]
    locations: list[LocationCatalogItem]
    minigames: list[MinigameCatalogItem]
    collectible_types: list[CollectibleTypeItem]
    stickers: list[StickerCatalogItem]
    hats: list[HatCatalogItem]
