"""OWASP API Top 10, HTTP hardening, JWT, IDOR, LGPD, and rate-limit tests."""

from __future__ import annotations

from datetime import UTC, datetime, timedelta

import jwt
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import Settings, get_settings
from app.models import DeviceLink, FamilyProfile, SaveState
from app.security import create_access_token


def _auth_guest(client: TestClient, device_id: str) -> dict:
    res = client.post(
        "/v1/auth/guest",
        json={"device_id": device_id, "platform": "android"},
    )
    assert res.status_code == 200
    return res.json()


def test_security_headers_crlf_sanitization_and_auth_no_store(client: TestClient) -> None:
    res = client.get("/health/live", headers={"X-Correlation-ID": "valid-cid_123"})
    assert res.status_code == 200
    assert res.headers["X-Correlation-ID"] == "valid-cid_123"
    assert res.headers["X-Request-ID"] == "valid-cid_123"
    assert res.headers["X-Content-Type-Options"] == "nosniff"
    assert res.headers["X-Frame-Options"] == "DENY"
    assert res.headers["Referrer-Policy"] == "strict-origin-when-cross-origin"
    assert "geolocation=()" in res.headers["Permissions-Policy"]
    assert res.headers["Cross-Origin-Opener-Policy"] == "same-origin"
    assert res.headers["Cross-Origin-Resource-Policy"] == "same-origin"
    assert "frame-ancestors 'none'" in res.headers["Content-Security-Policy"]

    # Inject CRLF / spaces -> replaced with clean UUID4
    evil = client.get("/health/live", headers={"X-Correlation-ID": "bad value\r\nX-Injected: 1"})
    assert evil.status_code == 200
    cid = evil.headers["X-Correlation-ID"]
    assert cid != "bad value\r\nX-Injected: 1"
    assert len(cid) == 36

    # Auth endpoints must forbid caching
    auth_res = client.post(
        "/v1/auth/guest",
        json={"device_id": "sec-cache-device-01", "platform": "android"},
    )
    assert auth_res.status_code == 200
    assert auth_res.headers.get("Cache-Control") == "no-store"
    assert auth_res.headers.get("Pragma") == "no-cache"


def test_cors_does_not_allow_arbitrary_origin_with_credentials(client: TestClient) -> None:
    res = client.options(
        "/v1/catalog",
        headers={
            "Origin": "https://evil.example.com",
            "Access-Control-Request-Method": "GET",
        },
    )
    assert res.headers.get("access-control-allow-origin") != "https://evil.example.com"
    assert res.headers.get("access-control-allow-credentials") != "true"


def test_production_settings_rejects_weak_jwt_wildcard_cors_and_disables_docs() -> None:
    with pytest.raises(ValidationError):
        Settings(app_env="production")

    with pytest.raises(ValidationError):
        Settings(
            app_env="production",
            jwt_secret_key="short",
            cors_allowed_origins=["https://143.47.116.241.nip.io"],
        )

    with pytest.raises(ValidationError):
        Settings(
            app_env="production",
            jwt_secret_key="A" * 40,
            cors_allowed_origins=["*"],
        )

    with pytest.raises(ValidationError):
        Settings(app_env="development", jwt_algorithm="none")

    with pytest.raises(ValidationError):
        Settings(app_env="development", jwt_expire_minutes=0)

    with pytest.raises(ValidationError):
        Settings(app_env="development", max_request_body_bytes=512)

    ok = Settings(
        app_env="production",
        jwt_secret_key="S" * 48,
        cors_allowed_origins="https://143.47.116.241.nip.io,https://bluey.example.com",
    )
    assert ok.is_production is True
    assert ok.docs_enabled is False
    assert ok.cors_allowed_origins == [
        "https://143.47.116.241.nip.io",
        "https://bluey.example.com",
    ]


def test_jwt_hardening_rejects_forged_expired_wrong_claims_and_repaired_device(
    client: TestClient,
) -> None:
    settings = get_settings()

    # Invalid signature
    assert (
        client.get("/v1/saves/me", headers={"Authorization": "Bearer invalid.jwt.token"}).status_code == 401
    )

    # alg=none forgery
    none_token = jwt.encode(
        {"sub": "fake", "device_id": "fake-dev"},
        "",
        algorithm="none",
    )
    assert client.get("/v1/saves/me", headers={"Authorization": f"Bearer {none_token}"}).status_code == 401

    # Expired token
    expired_token = create_access_token(
        "nonexistent-id",
        "expired-device",
        expires_delta=timedelta(minutes=-5),
    )
    assert client.get("/v1/saves/me", headers={"Authorization": f"Bearer {expired_token}"}).status_code == 401

    # Wrong audience
    now = datetime.now(UTC)
    wrong_aud = jwt.encode(
        {
            "sub": "123",
            "device_id": "dev-1",
            "iss": settings.jwt_issuer,
            "aud": "other-client",
            "jti": "jti-1",
            "iat": int(now.timestamp()),
            "nbf": int(now.timestamp()),
            "exp": int((now + timedelta(minutes=10)).timestamp()),
        },
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )
    assert client.get("/v1/saves/me", headers={"Authorization": f"Bearer {wrong_aud}"}).status_code == 401

    # Wrong issuer
    wrong_iss = jwt.encode(
        {
            "sub": "123",
            "device_id": "dev-1",
            "iss": "evil-issuer",
            "aud": settings.jwt_audience,
            "jti": "jti-2",
            "iat": int(now.timestamp()),
            "nbf": int(now.timestamp()),
            "exp": int((now + timedelta(minutes=10)).timestamp()),
        },
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )
    assert client.get("/v1/saves/me", headers={"Authorization": f"Bearer {wrong_iss}"}).status_code == 401

    # Missing device_id claim
    missing_device = jwt.encode(
        {
            "sub": "123",
            "iss": settings.jwt_issuer,
            "aud": settings.jwt_audience,
            "jti": "jti-3",
            "iat": int(now.timestamp()),
            "nbf": int(now.timestamp()),
            "exp": int((now + timedelta(minutes=10)).timestamp()),
        },
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )
    assert (
        client.get("/v1/saves/me", headers={"Authorization": f"Bearer {missing_device}"}).status_code == 401
    )

    # Re-paired device: old profile token must immediately fail with 401
    fam_a = _auth_guest(client, "device-repair-a")
    fam_b = _auth_guest(client, "device-repair-b")
    old_b_headers = {"Authorization": f"Bearer {fam_b['access_token']}"}
    assert client.get("/v1/saves/me", headers=old_b_headers).status_code == 200

    pair_res = client.post(
        "/v1/auth/pair",
        json={"device_id": "device-repair-b", "family_code": fam_a["family_code"]},
    )
    assert pair_res.status_code == 200
    assert client.get("/v1/saves/me", headers=old_b_headers).status_code == 401
    new_b_headers = {"Authorization": f"Bearer {pair_res.json()['access_token']}"}
    assert client.get("/v1/saves/me", headers=new_b_headers).status_code == 200


def test_idor_isolation_between_two_families(client: TestClient) -> None:
    fam_a = _auth_guest(client, "idor-tab-a")
    fam_b = _auth_guest(client, "idor-tab-b")
    headers_a = {"Authorization": f"Bearer {fam_a['access_token']}"}
    headers_b = {"Authorization": f"Bearer {fam_b['access_token']}"}

    # Family A saves Episode 1 progress
    put_a = client.put(
        "/v1/saves/me",
        headers=headers_a,
        json={
            "base_version": 0,
            "payload": {
                "completed_episodes": ["ep1_holidays"],
                "unlocked_stickers": ["balloon_red"],
                "minigame_high_scores": {"keepy_uppy": 25},
            },
        },
    )
    assert put_a.status_code == 200

    # Family B sees only its own clean save state
    get_b = client.get("/v1/saves/me", headers=headers_b)
    assert get_b.status_code == 200
    assert get_b.json()["version"] == 0
    assert get_b.json()["payload"]["completed_episodes"] == []
    assert get_b.json()["payload"]["unlocked_stickers"] == []
    assert get_b.json()["payload"]["minigame_high_scores"]["keepy_uppy"] == 0


def test_complete_lgpd_deletion_wipes_profile_devices_and_saves(
    client: TestClient,
    db_session: Session,
) -> None:
    fam_a = _auth_guest(client, "lgpd-device-1")
    fam_a_2 = client.post(
        "/v1/auth/pair",
        json={"device_id": "lgpd-device-2", "family_code": fam_a["family_code"]},
    ).json()

    headers_1 = {"Authorization": f"Bearer {fam_a['access_token']}"}
    headers_2 = {"Authorization": f"Bearer {fam_a_2['access_token']}"}
    profile_id = fam_a["profile_id"]

    # Store save data first
    assert (
        client.put(
            "/v1/saves/me",
            headers=headers_1,
            json={"base_version": 0, "payload": {"completed_episodes": ["ep1_holidays"]}},
        ).status_code
        == 200
    )

    # Execute LGPD deletion
    del_res = client.delete("/v1/auth/me", headers=headers_1)
    assert del_res.status_code == 204

    # Both devices' JWTs are immediately invalidated
    assert client.get("/v1/saves/me", headers=headers_1).status_code == 401
    assert client.get("/v1/saves/me", headers=headers_2).status_code == 401

    # Zero remnants in database
    assert db_session.get(FamilyProfile, profile_id) is None
    assert db_session.scalars(select(DeviceLink).where(DeviceLink.profile_id == profile_id)).all() == []
    assert db_session.scalars(select(SaveState).where(SaveState.profile_id == profile_id)).all() == []


def test_oversized_body_sqli_and_input_validation(client: TestClient) -> None:
    fam = _auth_guest(client, "validation-device-01")
    headers = {"Authorization": f"Bearer {fam['access_token']}"}

    # Oversized body (> 1 MiB) -> 413 PAYLOAD_TOO_LARGE
    oversized = client.put(
        "/v1/saves/me",
        content=b'{"base_version":0,"payload":{"active_character":"' + (b"a" * 1_100_000) + b'"}}',
        headers={**headers, "Content-Type": "application/json"},
    )
    assert oversized.status_code == 413
    assert oversized.json()["error"]["code"] == "PAYLOAD_TOO_LARGE"

    # Invalid Content-Length -> 400
    bad_cl = client.post(
        "/v1/auth/guest",
        content=b'{"device_id":"abc-123"}',
        headers={"Content-Type": "application/json", "Content-Length": "not-an-int"},
    )
    assert bad_cl.status_code == 400
    assert bad_cl.json()["error"]["code"] == "INVALID_CONTENT_LENGTH"

    # SQLi string in device_id rejected cleanly (422) without 500
    sqli_auth = client.post(
        "/v1/auth/guest",
        json={"device_id": "' OR 1=1; DROP TABLE family_profiles; --", "platform": "android"},
    )
    assert sqli_auth.status_code == 422
    assert sqli_auth.json()["error"]["code"] == "VALIDATION_ERROR"

    # Negative collectible / score counts rejected cleanly (422)
    neg_save = client.put(
        "/v1/saves/me",
        headers=headers,
        json={"base_version": 0, "payload": {"collectibles": {"heeler_house_books": -5}}},
    )
    assert neg_save.status_code == 422


def test_rate_limit_blocks_auth_brute_force_while_health_stays_up(client: TestClient) -> None:
    limit = get_settings().rate_limit_auth_per_minute
    for _ in range(limit):
        res = client.post(
            "/v1/auth/pair",
            json={"device_id": "brute-force-device", "family_code": "BLUEY-9999"},
        )
        assert res.status_code == 404

    blocked = client.post(
        "/v1/auth/pair",
        json={"device_id": "brute-force-device", "family_code": "BLUEY-9999"},
    )
    assert blocked.status_code == 429
    assert "Retry-After" in blocked.headers
    assert blocked.headers.get("X-RateLimit-Remaining") == "0"
    assert blocked.json()["error"]["code"] == "RATE_LIMIT_EXCEEDED"

    # Health probes are never blocked by rate limiter
    assert client.get("/health/live").status_code == 200
