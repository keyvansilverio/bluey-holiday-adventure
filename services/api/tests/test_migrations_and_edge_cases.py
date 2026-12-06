from pathlib import Path

from alembic.config import Config
from fastapi.testclient import TestClient

from alembic import command


def test_alembic_upgrade_head_on_sqlite(tmp_path: Path, monkeypatch) -> None:
    db_path = tmp_path / "alembic_test.db"
    db_url = f"sqlite:///{db_path}"
    monkeypatch.setenv("DATABASE_URL", db_url)
    monkeypatch.setenv("ALEMBIC_SKIP_LOGGING_CONFIG", "1")

    api_root = Path(__file__).resolve().parents[1]
    cfg = Config(str(api_root / "alembic.ini"))
    cfg.set_main_option("script_location", str(api_root / "alembic"))
    cfg.set_main_option("sqlalchemy.url", db_url)

    command.upgrade(cfg, "head")
    assert db_path.exists()


def test_save_ignores_unknown_payload_keys_and_allows_hat_unequip(client: TestClient) -> None:
    auth = client.post(
        "/v1/auth/guest",
        json={"device_id": "godot-client-1", "platform": "android"},
    ).json()
    headers = {"Authorization": f"Bearer {auth['access_token']}"}

    # Equip hat first
    resp1 = client.put(
        "/v1/saves/me",
        headers=headers,
        json={
            "base_version": 0,
            "payload": {
                "language": "pt-BR",
                "active_character": "bluey",
                "equipped_hats": {
                    "bluey": "wizard_cone",
                    "bingo": "none",
                    "bandit": "none",
                    "chilli": "none",
                },
                "extra_client_field": "ignored-safely",
            },
        },
    )
    assert resp1.status_code == 200
    assert resp1.json()["payload"]["equipped_hats"]["bluey"] == "wizard_cone"

    # Unequip hat back to "none" (latest-wins)
    resp2 = client.put(
        "/v1/saves/me",
        headers=headers,
        json={
            "base_version": 1,
            "payload": {
                "language": "pt-BR",
                "active_character": "bluey",
                "equipped_hats": {"bluey": "none", "bingo": "none", "bandit": "none", "chilli": "none"},
            },
        },
    )
    assert resp2.status_code == 200
    assert resp2.json()["version"] == 2
    assert resp2.json()["payload"]["equipped_hats"]["bluey"] == "none"
