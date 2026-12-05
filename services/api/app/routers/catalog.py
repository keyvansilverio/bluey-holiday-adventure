from fastapi import APIRouter

from app.catalog import get_catalog
from app.schemas import CatalogResponse

router = APIRouter(prefix="/v1", tags=["catalog"])


@router.get("/catalog", response_model=CatalogResponse)
def read_catalog() -> CatalogResponse:
    """Return metadata for all episodes, locations, minigames, collectible types, stickers, and hats."""
    return get_catalog()
