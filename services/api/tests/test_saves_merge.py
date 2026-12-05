from fastapi.testclient import TestClient


def test_initial_save_and_monotonic_two_device_merge(client: TestClient) -> None:
    # Device A creates guest profile
    auth_a = client.post(
        "/v1/auth/guest",
        json={"device_id": "tab-s8-plus", "platform": "android"},
    ).json()
    headers_a = {"Authorization": f"Bearer {auth_a['access_token']}"}

    # Device B pairs with same family code
    auth_b = client.post(
        "/v1/auth/pair",
        json={"device_id": "pixel-phone", "family_code": auth_a["family_code"]},
    ).json()
    headers_b = {"Authorization": f"Bearer {auth_b['access_token']}"}

    # Initial GET returns version 0 with default payload
    init_resp = client.get("/v1/saves/me", headers=headers_a)
    assert init_resp.status_code == 200
    init_data = init_resp.json()
    assert init_data["version"] == 0
    assert init_data["payload"]["language"] == "pt-BR"
    assert init_data["payload"]["active_character"] == "bluey"
    assert init_data["payload"]["unlocked_locations"] == ["heeler_house", "backyard"]

    # Device A completes Episode 1 & gets Keepy Uppy score 14
    put_a = client.put(
        "/v1/saves/me",
        headers=headers_a,
        json={
            "base_version": 0,
            "payload": {
                "language": "pt-BR",
                "active_character": "bluey",
                "equipped_hats": {
                    "bluey": "princess_tiara",
                    "bingo": "none",
                    "bandit": "none",
                    "chilli": "none",
                },
                "unlocked_locations": ["heeler_house", "backyard"],
                "map_pieces": ["bandit"],
                "completed_episodes": ["ep1_holidays"],
                "unlocked_minigames": ["keepy_uppy"],
                "collectibles": {
                    "heeler_house_books": 2,
                    "backyard_nature": 1,
                },
                "unlocked_stickers": ["balloon_red", "zoo_lion"],
                "minigame_high_scores": {
                    "keepy_uppy": 14,
                    "ground_is_lava": 0,
                    "chattermax_chase": 0,
                    "magic_xylophone": 0,
                },
            },
        },
    )
    assert put_a.status_code == 200
    data_a = put_a.json()
    assert data_a["version"] == 1

    # Device B was offline (base_version=0) with different progress & lower keepy_uppy score
    put_b = client.put(
        "/v1/saves/me",
        headers=headers_b,
        json={
            "base_version": 0,
            "payload": {
                "language": "en-US",
                "active_character": "bingo",
                "equipped_hats": {
                    "bluey": "princess_tiara",
                    "bingo": "floral_hat",
                    "bandit": "none",
                    "chilli": "none",
                },
                "unlocked_locations": ["heeler_house", "backyard", "playground"],
                "map_pieces": ["stripe"],
                "completed_episodes": [],
                "unlocked_minigames": ["ground_is_lava"],
                "collectibles": {
                    "heeler_house_books": 1,
                    "backyard_popsicles": 3,
                },
                "unlocked_stickers": ["balloon_red", "rubber_ducky"],
                "minigame_high_scores": {
                    "keepy_uppy": 9,
                    "ground_is_lava": 5,
                    "chattermax_chase": 0,
                    "magic_xylophone": 0,
                },
            },
        },
    )
    assert put_b.status_code == 200
    merged = put_b.json()
    assert merged["version"] == 2
    assert merged["updated_at"]

    p = merged["payload"]
    # Monotonic set unions
    assert set(p["completed_episodes"]) == {"ep1_holidays"}
    assert set(p["map_pieces"]) == {"bandit", "stripe"}
    assert set(p["unlocked_locations"]) == {"heeler_house", "backyard", "playground"}
    assert set(p["unlocked_minigames"]) == {"keepy_uppy", "ground_is_lava"}
    assert set(p["unlocked_stickers"]) == {"balloon_red", "zoo_lion", "rubber_ducky"}

    # Monotonic per-key max()
    assert p["collectibles"] == {
        "backyard_nature": 1,
        "backyard_popsicles": 3,
        "heeler_house_books": 2,
    }
    assert p["minigame_high_scores"] == {
        "chattermax_chase": 0,
        "ground_is_lava": 5,
        "keepy_uppy": 14,
        "magic_xylophone": 0,
    }

    # Latest-wins fields
    assert p["language"] == "en-US"
    assert p["active_character"] == "bingo"
    assert p["equipped_hats"] == {
        "bluey": "princess_tiara",
        "bingo": "floral_hat",
        "bandit": "none",
        "chilli": "none",
    }

    # Device A pulls latest and receives identical merged payload
    get_a = client.get("/v1/saves/me", headers=headers_a)
    assert get_a.status_code == 200
    assert get_a.json()["version"] == 2
    assert get_a.json()["payload"] == p
