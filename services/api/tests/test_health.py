from fastapi.testclient import TestClient

from app.database import get_db


def test_health_live(client: TestClient) -> None:
    resp = client.get("/health/live")
    assert resp.status_code == 200
    assert resp.json() == {"status": "ok"}


def test_health_ready(client: TestClient) -> None:
    resp = client.get("/health/ready")
    assert resp.status_code == 200
    assert resp.json() == {"status": "ready"}


def test_health_ready_returns_503_when_db_broken(client: TestClient) -> None:
    class _BrokenSession:
        def execute(self, *_args, **_kwargs):
            raise RuntimeError("db down")

    def _broken_db():
        yield _BrokenSession()

    client.app.dependency_overrides[get_db] = _broken_db
    resp = client.get("/health/ready")
    assert resp.status_code == 503
