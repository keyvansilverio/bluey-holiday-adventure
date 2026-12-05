import re

from fastapi.testclient import TestClient


def test_guest_auth_creates_and_reuses_profile(client: TestClient) -> None:
    resp1 = client.post(
        "/v1/auth/guest",
        json={"device_id": "galaxy-tab-s8-001", "platform": "android"},
    )
    assert resp1.status_code == 200
    data1 = resp1.json()
    assert data1["access_token"]
    assert data1["profile_id"]
    assert re.fullmatch(r"BLUEY-[2-9A-HJ-NP-Z]{4}", data1["family_code"])

    # Idempotent repeat call for same device_id
    resp2 = client.post(
        "/v1/auth/guest",
        json={"device_id": "galaxy-tab-s8-001", "platform": "android"},
    )
    assert resp2.status_code == 200
    data2 = resp2.json()
    assert data2["profile_id"] == data1["profile_id"]
    assert data2["family_code"] == data1["family_code"]


def test_pair_links_second_device_to_same_family_profile(client: TestClient) -> None:
    guest_resp = client.post(
        "/v1/auth/guest",
        json={"device_id": "device-a", "platform": "android"},
    )
    assert guest_resp.status_code == 200
    guest_data = guest_resp.json()

    # Pair with lowercase + extra whitespace to verify normalization
    pair_resp = client.post(
        "/v1/auth/pair",
        json={
            "device_id": "device-b",
            "family_code": f"  {guest_data['family_code'].lower()}  ",
        },
    )
    assert pair_resp.status_code == 200
    pair_data = pair_resp.json()
    assert pair_data["profile_id"] == guest_data["profile_id"]
    assert pair_data["family_code"] == guest_data["family_code"]
    assert pair_data["access_token"]


def test_pair_unknown_family_code_returns_404(client: TestClient) -> None:
    resp = client.post(
        "/v1/auth/pair",
        json={"device_id": "device-x", "family_code": "BLUEY-0000"},
    )
    assert resp.status_code == 404


def test_saves_requires_valid_bearer_token(client: TestClient) -> None:
    resp_missing = client.get("/v1/saves/me")
    assert resp_missing.status_code == 401

    resp_invalid = client.get(
        "/v1/saves/me",
        headers={"Authorization": "Bearer not-a-valid-jwt"},
    )
    assert resp_invalid.status_code == 401
