from app.schemas import SavePayload


def _union_ordered(existing: list[str], incoming: list[str]) -> list[str]:
    """Merge two string lists into an order-preserving deduplicated union."""
    seen: set[str] = set()
    merged: list[str] = []
    for item in [*existing, *incoming]:
        if item and item not in seen:
            seen.add(item)
            merged.append(item)
    return merged


def _max_dict(existing: dict[str, int], incoming: dict[str, int]) -> dict[str, int]:
    """Take element-wise max() across keys, clamping negative inputs to 0."""
    all_keys = sorted(set(existing.keys()) | set(incoming.keys()))
    return {
        key: max(0, int(existing.get(key, 0)), int(incoming.get(key, 0)))
        for key in all_keys
    }


def merge_save_payloads(server: SavePayload, incoming: SavePayload) -> SavePayload:
    """
    Conflict-safe monotonic merge between server state and incoming device save:
    - Unions sets: completed_episodes, map_pieces, unlocked_locations,
      unlocked_minigames, unlocked_stickers
    - Takes max() per key on collectibles and minigame_high_scores
    - Latest-wins on equipped_hats, language, and active_character
    """
    merged_hats = {**server.equipped_hats, **incoming.equipped_hats}

    return SavePayload(
        language=incoming.language,
        active_character=incoming.active_character,
        equipped_hats=merged_hats,
        unlocked_locations=_union_ordered(server.unlocked_locations, incoming.unlocked_locations),
        map_pieces=_union_ordered(server.map_pieces, incoming.map_pieces),
        completed_episodes=_union_ordered(server.completed_episodes, incoming.completed_episodes),
        unlocked_minigames=_union_ordered(server.unlocked_minigames, incoming.unlocked_minigames),
        collectibles=_max_dict(server.collectibles, incoming.collectibles),
        unlocked_stickers=_union_ordered(server.unlocked_stickers, incoming.unlocked_stickers),
        minigame_high_scores=_max_dict(server.minigame_high_scores, incoming.minigame_high_scores),
    )
