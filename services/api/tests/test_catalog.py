from fastapi.testclient import TestClient


def test_catalog_contains_complete_game_metadata(client: TestClient) -> None:
    resp = client.get("/v1/catalog")
    assert resp.status_code == 200
    data = resp.json()

    assert [e["id"] for e in data["episodes"]] == [
        "ep1_holidays",
        "ep2_rescue",
        "ep3_chattermax",
        "ep4_treasure",
    ]
    assert data["episodes"][0]["playable"] is True

    assert [loc["id"] for loc in data["locations"]] == [
        "heeler_house",
        "playground",
        "backyard",
        "creek",
        "beach",
    ]
    assert [mg["id"] for mg in data["minigames"]] == [
        "keepy_uppy",
        "ground_is_lava",
        "chattermax_chase",
        "magic_xylophone",
    ]
    assert [ct["id"] for ct in data["collectible_types"]] == [
        "books",
        "toys",
        "nature",
        "popsicles",
    ]
    sticker_ids = {s["id"] for s in data["stickers"]}
    assert {"balloon_red", "duck_rubber", "lion_zoo", "bandit_80s"} <= sticker_ids
    assert len(sticker_ids) == 16

    hat_ids = {h["id"] for h in data["hats"]}
    assert hat_ids == {"none", "princess_tiara", "floral_hat", "wizard_cone", "camo_hat", "bonnet"}
