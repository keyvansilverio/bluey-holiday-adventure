from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

SafeIdentifier = Annotated[str, Field(min_length=1, max_length=64)]
NonNegativeScore = Annotated[int, Field(ge=0, le=1_000_000)]
DeviceIdStr = Annotated[str, Field(min_length=3, max_length=128, pattern=r"^[A-Za-z0-9._:-]{3,128}$")]
FamilyCodeStr = Annotated[str, Field(min_length=4, max_length=32, pattern=r"^[A-Za-z0-9-]{4,32}$")]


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
    device_id: DeviceIdStr
    platform: Literal["android", "ios", "desktop"] = "android"

    @field_validator("device_id", mode="before")
    @classmethod
    def _strip_device_id(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class PairAuthRequest(BaseModel):
    device_id: DeviceIdStr
    family_code: FamilyCodeStr
    platform: Literal["android", "ios", "desktop"] = "android"

    @field_validator("device_id", "family_code", mode="before")
    @classmethod
    def _strip_identifiers(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class AuthResponse(BaseModel):
    access_token: str
    profile_id: str
    family_code: str


class SavePayload(BaseModel):
    """Cloud save structure matching Godot GameState.to_save_dict() with bounded fields."""

    model_config = ConfigDict(extra="ignore")

    language: Literal["pt-BR", "en-US"] = "pt-BR"
    active_character: SafeIdentifier = "bluey"
    equipped_hats: dict[SafeIdentifier, SafeIdentifier] = Field(default_factory=_default_hats, max_length=64)
    unlocked_locations: list[SafeIdentifier] = Field(
        default_factory=lambda: ["heeler_house", "backyard"], max_length=64
    )
    map_pieces: list[SafeIdentifier] = Field(default_factory=list, max_length=64)
    completed_episodes: list[SafeIdentifier] = Field(default_factory=list, max_length=64)
    unlocked_minigames: list[SafeIdentifier] = Field(default_factory=list, max_length=64)
    collectibles: dict[SafeIdentifier, NonNegativeScore] = Field(default_factory=dict, max_length=64)
    unlocked_stickers: list[SafeIdentifier] = Field(default_factory=list, max_length=128)
    minigame_high_scores: dict[SafeIdentifier, NonNegativeScore] = Field(
        default_factory=_default_minigame_scores, max_length=64
    )


class SaveUpdateRequest(BaseModel):
    base_version: int = Field(default=0, ge=0, le=10_000_000)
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
