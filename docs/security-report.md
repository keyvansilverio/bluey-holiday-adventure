# Security Audit Report — Bluey: Holiday Adventure

> **Scope:** Application Security (OWASP API Security Top 10), Mobile Security (OWASP MASVS for Godot 4 Android), Infrastructure-as-Code / Cloud Security (Oracle OCI Always Free), and Continuous Verification across `services/api`, `game`, `infra`, `.github/workflows`, and `scripts/security-audit.sh`.  
> **Methodology:** Static Application Security Testing (SAST), Software Composition Analysis (SCA), IaC scanning, OWASP MASVS static & headless runtime verification, automated `FastAPI TestClient` security regression tests, and live HTTPS smoke & header verification against OCI (`https://143.47.116.241.nip.io`).

---

## 1. Executive Summary

The security hardening pass addressed risks across all three layers of **Bluey: Holiday Adventure**:

1. **Backend API (`services/api/`):** Added strict production configuration guardrails (`Settings` rejecting default/short JWT secrets and wildcard `*` CORS outside dev/test), complete JWT claims (`iss`, `aud`, `jti`, `nbf`, `iat`, `exp`) with active `DeviceLink` ownership verification (blocking revoked/re-paired device tokens), HTTP hardening middlewares (`CorrelationIdMiddleware`, `SecurityHeadersMiddleware` with `Cache-Control: no-store` on `/v1/auth*`, `BodySizeLimitMiddleware` enforcing `1 MiB`, `RateLimitMiddleware` enforcing `20/min` on auth & `120/min` default), `TrustedHostMiddleware`, structured/sanitized error handlers, strict Pydantic input bounds, and **`DELETE /v1/auth/me` (`204`)** for full LGPD data erasure.
2. **Godot 4 Android Client (`game/`):** Migrated cloud session & family pairing metadata to encrypted storage at `user://bluey_cloud_meta_v2.enc` via `FileAccess.open_encrypted_with_pass` (with legacy plaintext cleanup), added `SaveSync.validate_backend_url()` enforcing `https://` in release builds, sanitized error messages (`format_sync_error()`), implemented `delete_cloud_account()`, verified least-privilege Android permissions (`permissions/internet=true`, `permissions/access_network_state=true`), and added `game/scripts/core/security_self_test.gd`.
3. **OCI Always Free Infrastructure & CI/CD (`infra/`, `.github/workflows/ci.yml`):** Hardened `Caddyfile` (`max_size 1MB`, `Permissions-Policy`, HSTS, CSP, stripped `Server`/`X-Powered-By`), tightened `docker-compose*.yml` (`CORS_ALLOWED_ORIGINS`, `TRUSTED_HOSTS`, `TRUST_PROXY_HEADERS=true`, `ENABLE_API_DOCS=false`, `cap_drop: [ALL]`, `read_only: true`, `no-new-privileges:true`), enforced Always Free resource quota `validation` blocks in Terraform, pinned SHA actions in CI, and verified `PASS: 19 | FAIL: 0 | SKIP: 0` with `./scripts/security-audit.sh --strict`.

| Domain | Tool / Control | Coverage |
| :--- | :--- | :--- |
| **API Security (OWASP API Top 10)** | `pytest` + `TestClient` ([`test_security.py`](../services/api/tests/test_security.py)) | 8 dedicated tests (headers/CRLF, CORS, prod `Settings`, JWT forgery/re-pair revocation, IDOR, LGPD `DELETE /v1/auth/me`, 413 body cap, SQLi/input validation, 429 rate limit) + 11 functional tests |
| **Backend SAST & Lint** | `bandit -r app -ll` + `ruff check app tests alembic` | 1,191 Python LOC scanned (0 Medium/High findings, 0 lint errors) |
| **Backend & Container SCA** | `pip-audit` + `trivy fs --scanners vuln,misconfig,secret` | 0 known CVEs in Python dependencies (upgraded `pytest>=9.0.3`), 0 secrets/misconfigs |
| **Mobile Security (OWASP MASVS)** | `Godot --headless` ([`security_self_test.gd`](../game/scripts/core/security_self_test.gd)) + static checks in [`security-audit.sh`](../scripts/security-audit.sh) | Encrypted `user://bluey_cloud_meta_v2.enc`, HTTPS URL validation, signed `arm64-v8a` least-privilege `export_presets.cfg`, zero secret logging |
| **IaC & Containers** | `checkov` + `trivy config infra` + `terraform validate` + `docker compose config` | OCI Terraform (`fmt` + `validate`), multi-arch `Dockerfile`, 4 Docker Compose stacks, GitHub Actions CI |

---

## 2. Threat Model (STRIDE & Trust Boundaries)

```mermaid
flowchart LR
    Player["Android Tablet / Client (Godot 4)"] -->|"HTTPS TLS 1.2+ / JSON"| Edge["Caddy Reverse Proxy (app-vm)"]
    Edge -->|"HTTP internal + X-Forwarded-*"| API["FastAPI API (Uvicorn, non-root)"]
    API -->|"Parameterized SQL (SQLAlchemy 2.0) over 10.0.1.0/24"| PG["PostgreSQL 16 (data-vm)"]
    Player -->|"Encrypted local session (AES)"| Local["user://bluey_cloud_meta_v2.enc"]
```

| Threat (STRIDE) | Asset / Boundary | Pre-Hardening Vector | Implemented Mitigation |
| :--- | :--- | :--- | :--- |
| **Spoofing** | `POST /v1/auth/guest`, `/pair`, JWT Bearer | Minimal JWT claims (`sub`, `exp`); old device JWT remained usable after re-pairing to a different family profile. | Full JWT claims (`iss`, `aud`, `jti`, `nbf`, `iat`, `exp`) enforced in `decode_access_token`; `get_current_profile` checks `DeviceLink` exists and matches `profile.id`. |
| **Tampering** | HTTP bodies, `SavePayload`, correlation headers | Unbounded request body size in FastAPI; unbounded dict/list lengths and negative values in `SavePayload`; unvalidated `X-Correlation-ID`. | `BodySizeLimitMiddleware` (`413 > 1 MiB`) + Caddy `max_size 1MB`; strict Pydantic v2 bounds (`NonNegativeScore`, `SafeIdentifier`, `DeviceIdStr`, `FamilyCodeStr`); CRLF-safe `CorrelationIdMiddleware`. |
| **Information Disclosure** | Local Android storage, error payloads, API docs | Plaintext `bluey_cloud_meta_v1.json`; OpenAPI `/docs` enabled unconditionally; missing `no-store` on `/v1/auth/*` and `Permissions-Policy` in `Caddyfile`. | `open_encrypted_with_pass` (`bluey_cloud_meta_v2.enc`); `docs_enabled=False` in production (`404`); `Cache-Control: no-store` & `Pragma: no-cache` on `/v1/auth*`; sanitized `errors.py` handlers; zero secret logging. |
| **Denial of Service** | `/v1/auth/*` & `/v1/saves/me` | No rate limiting on auth/pair endpoints; potential brute-force against `BLUEY-XXXX` family codes. | `RateLimitMiddleware` sliding window (`20 req/min` on `/v1/auth/guest` & `/v1/auth/pair`, `120 req/min` default, `/health/*` & `OPTIONS` exempt -> `429` + `Retry-After`). |
| **Elevation of Privilege** | Production config, Docker containers, OCI VMs | Wildcard CORS and dev JWT secret allowed in `app_env=production`; OCI `iptables` `INPUT` rules appended after default `REJECT`. | `Settings` validator blocks startup in prod with weak JWT secret or `*` CORS; non-root `appuser` (`UID 10001`), `cap_drop: [ALL]`, `read_only: true`; `iptables` rules inserted at position 5 before `REJECT`; `TrustedHostMiddleware`. |

---

## 3. Key Findings & Remediations

### 3.1 Backend (`services/api/`)

1. **[HIGH — Remediated] Production Config & JWT Hardening (`app/config.py`, `app/security.py`):**
   - `Settings` enforces `is_production` validation: rejects default or `< 32`-char `JWT_SECRET_KEY`, rejects `"*"` in `CORS_ALLOWED_ORIGINS`, restricts `jwt_algorithm` to `HS256`/`HS384`/`HS512`, and disables Swagger/OpenAPI (`/docs`, `/redoc`, `/openapi.json`) automatically when `APP_ENV=production`.
   - `create_access_token` and `decode_access_token` require `sub`, `device_id`, `iss`, `aud`, `jti`, `iat`, `nbf`, and `exp`.
   - `get_current_profile` validates both `FamilyProfile` and `DeviceLink.profile_id == profile.id`, immediately revoking stale tokens if a device is re-paired or deleted.
2. **[HIGH — Remediated] HTTP Middlewares, Body Cap & Rate Limiting (`app/middleware.py`, `app/rate_limit.py`, `app/main.py`):**
   - Mounted `CorrelationIdMiddleware`, `SecurityHeadersMiddleware`, `TrustedHostMiddleware`, `CORSMiddleware` (`allow_credentials=False`), `RateLimitMiddleware` (`20/min` on auth endpoints, `120/min` default), and `BodySizeLimitMiddleware` (`1 MiB` cap returning `413 PAYLOAD_TOO_LARGE`).
   - Added structured JSON logging (`app/logging_config.py`) and sanitized exception handlers (`app/errors.py`).
3. **[MEDIUM — Remediated] Complete LGPD Erasure & Input Bounds (`app/routers/auth.py`, `app/schemas.py`):**
   - Added `DELETE /v1/auth/me` (`204 No Content`) atomically removing all `DeviceLink`, `SaveState`, and `FamilyProfile` records.
   - Restricted `device_id` (`^[A-Za-z0-9._:-]{3,128}$`), `platform` (`android`/`ios`/`desktop`), `family_code` (`^[A-Za-z0-9-]{4,32}$`), and `SavePayload` collection sizes/scores.
4. **[MEDIUM — Remediated] SCA Vulnerability in Dev Dependencies (`pyproject.toml`, `requirements.txt`):**
   - `pip-audit` flagged `PYSEC-2026-1845` on `pytest 8.4.2`; upgraded constraint to `pytest>=9.0.3,<10.0.0` (installed `9.2.0`), achieving `No known vulnerabilities found`.

### 3.2 Godot 4 Android Client (`game/`)

1. **[HIGH — Remediated] Encrypted Local Cloud Session (`game/scripts/autoload/save_sync.gd`):**
   - Cloud credentials (`access_token`, `profile_id`, `family_code`, `device_id`, `backend_base_url`) moved from plaintext JSON to `user://bluey_cloud_meta_v2.enc` using `FileAccess.open_encrypted_with_pass` with a device-derived SHA-256 passphrase (`_derive_storage_passphrase()`), automatically migrating and removing legacy `user://bluey_cloud_meta_v1.json`.
2. **[HIGH — Remediated] Transport & URL Validation (`game/scripts/autoload/save_sync.gd`):**
   - `SaveSync.validate_backend_url(raw_url, enforce_https)` rejects unsafe schemes (`javascript:`, `file:`, `data:`), userinfo (`@`), path traversal (`..`), control characters, and non-local `http://` URLs in release builds (allowing `localhost`, `127.0.0.1`, and `10.0.2.2` for local development).
3. **[MEDIUM — Remediated] Least Privilege, Sanitized Errors & LGPD (`game/export_presets.cfg`, `save_sync.gd`):**
   - `export_presets.cfg` requests only `permissions/internet=true` and `permissions/access_network_state=true` (no camera, mic, location, or external storage permissions) and targets signed `arm64-v8a`.
   - Added `format_sync_error()`, `clear_session()`, and `delete_cloud_account()` (`DELETE /v1/auth/me` + local wipe) with zero token logging.

### 3.3 OCI Always Free Infrastructure & CI/CD (`infra/`, `.github/workflows/ci.yml`)

1. **[HIGH — Remediated] Caddyfile, Compose & Host Firewall Hardening:**
   - `infra/docker/Caddyfile`: enforced `max_size 1MB`, `Permissions-Policy "geolocation=(), camera=(), microphone=()"`, `HSTS`, `CSP`, `X-Content-Type-Options`, `X-Frame-Options`, `-Server`, `-X-Powered-By`.
   - `infra/compose/docker-compose*.yml`: configured `CORS_ALLOWED_ORIGINS`, `TRUSTED_HOSTS`, `TRUST_PROXY_HEADERS=true`, `ENABLE_API_DOCS=false`, `RATE_LIMIT_ENABLED=true`, `no-new-privileges:true`, `cap_drop: [ALL]`, `read_only: true`, and `tmpfs` (`noexec,nosuid`).
   - Fixed OCI Ubuntu `iptables` insertion index (`-I INPUT 5`) in live VMs, `cloud-init*.yaml`, and `bootstrap-vm.sh` so allow rules precede the default `REJECT` rule.
2. **[INFO — Documented Checkov Exceptions] OCI Always Free Guardrails (`infra/oci/terraform/`):**
   - Strict `validation` blocks keep compute (`1–4` OCPUs, `1–24` GB RAM) and storage (`50–100` GB/volume, `150 GB <= 200 GB` total) inside Always Free quotas.
   - Documented `#checkov:skip=CKV_OCI_3` (Block Volume KMS CMK) and `#checkov:skip=CKV_OCI_9` (Object Storage KMS CMK): OCI Vault CMK incurs paid charges outside Always Free scope; Oracle-managed encryption at rest plus client-side AES-256-CBC backup encryption (`infra/oci/backup-postgres.sh`) remain active.

---

## 4. OWASP Compliance Matrices

### 4.1 OWASP API Security Top 10 (2023)

| Category | Risk in Bluey Holiday Adventure | Implemented Controls | Verification |
| :--- | :--- | :--- | :--- |
| **API1: Broken Object Level Authorization (IDOR)** | Reading/overwriting another family's cloud save | `profile_id` derived solely from validated JWT `sub` + verified `DeviceLink` ownership (`get_current_profile`). | `test_idor_isolation_between_two_families` |
| **API2: Broken Authentication** | JWT forgery (`alg=none`), expired/wrong-audience tokens, brute-forcing `BLUEY-XXXX`, stale re-paired tokens | Strict `iss`/`aud`/`jti`/`nbf`/`exp` validation; active `DeviceLink.profile_id == profile.id` check; `20/min` rate limit on `/v1/auth/guest` & `/v1/auth/pair`. | `test_jwt_hardening_*`, `test_rate_limit_*` |
| **API3: Broken Object Property Level Authorization** | Unbounded payload injection or negative score tampering | Pydantic v2 typed DTOs (`extra="ignore"`), bounded lists/dicts, `NonNegativeScore` (`0..1_000_000`), `SafeIdentifier`. | `app/schemas.py`, `test_oversized_body_sqli_and_input_validation` |
| **API4: Unrestricted Resource Consumption** | Oversized JSON payloads or request floods | `BodySizeLimitMiddleware` (`413 > 1 MiB`), Caddy `max_size 1MB`, `RateLimitMiddleware` (`429` + `Retry-After`). | `test_oversized_body_*`, `test_rate_limit_*` |
| **API5: Broken Function Level Authorization** | Access to `/v1/saves/me` after LGPD account deletion | `DELETE /v1/auth/me` deletes `DeviceLink`, `SaveState`, and `FamilyProfile`; `get_current_profile` immediately returns `401`. | `test_complete_lgpd_deletion_*` |
| **API6: Unrestricted Access to Sensitive Business Flows** | Automated brute-force pairing against `/v1/auth/pair` | Sliding-window per-IP/route rate limiter (`20/min`) returning `429` while keeping `/health/*` available. | `test_rate_limit_blocks_auth_brute_force_while_health_stays_up` |
| **API7: Server Side Request Forgery (SSRF)** | Backend performs no user-supplied outbound fetches; client URL injection mitigated | Strict `validate_backend_url` in Godot `SaveSync`; zero server-side outbound URL fetching. | `security_self_test.gd` |
| **API8: Security Misconfiguration** | Weak `JWT_SECRET_KEY`, `CORS *`, exposed `/docs`, missing HTTP security headers | Production `Settings` validator, `docs_enabled=False`, `SecurityHeadersMiddleware`, `TrustedHostMiddleware`, hardened `Caddyfile`. | `test_production_settings_*`, `test_security_headers_*`, live `curl` |
| **API9: Improper Inventory Management** | Unversioned/undocumented endpoints or exposed OpenAPI in prod | Versioned `/v1/*` routes + `/health/{live,ready}`; `/docs`, `/redoc`, `/openapi.json` return `404` in production. | Live `curl /docs` (`404`) |
| **API10: Unsafe Consumption of APIs** | Client consuming malformed/untrusted backend errors or cleartext endpoints | Godot `SaveSync` validates HTTPS URLs and handles non-2xx/timeouts gracefully via `format_sync_error()` without blocking offline play. | `save_sync.gd`, `security_self_test.gd` |

### 4.2 OWASP MASVS (Mobile Application Security Verification Standard)

| MASVS Category | Requirement | Implementation in `game/` | Verification |
| :--- | :--- | :--- | :--- |
| **MASVS-STORAGE-1** | Encrypted local storage of auth tokens & profile metadata | `FileAccess.open_encrypted_with_pass` writing `user://bluey_cloud_meta_v2.enc` and removing legacy plaintext `v1.json`. | `security_self_test.gd` + `security-audit.sh` |
| **MASVS-NETWORK-1** | TLS enforcement for remote cloud sync | `SaveSync.validate_backend_url()` requires `https://` in release builds (permitting loopback only for local dev). | `security_self_test.gd` + `security-audit.sh` |
| **MASVS-PLATFORM-1** | Minimal Android permissions & signed `arm64-v8a` build | `export_presets.cfg` requests only `internet` & `access_network_state`, signed `arm64-v8a`. | `security-audit.sh` + `apksigner verify` |
| **MASVS-CODE-2** | Zero sensitive token/secret logging & sanitized error UI | No `print`/`push_warning`/`push_error` of tokens/secrets in `game/scripts/`; `format_sync_error()` + `delete_cloud_account()`. | `security-audit.sh` + `security_self_test.gd` |

---

## 5. Consolidated Verification Results

### 5.1 Local & CI Automated Security Suite (`./scripts/security-audit.sh --strict`)

| Check / Tool | Command | Result |
| :--- | :--- | :--- |
| **Backend Lint (ruff)** | `.venv/bin/ruff check app tests alembic` | `All checks passed!` |
| **Backend SAST (bandit)** | `.venv/bin/bandit -r app -ll` | `No issues identified.` (`0` findings across `1,191` LOC) |
| **Backend SCA (pip-audit)** | `.venv/bin/pip-audit` | `No known vulnerabilities found` |
| **Backend Security Tests** | `.venv/bin/pytest -v tests/test_security.py` | `8 passed` |
| **Backend Full Suite** | `.venv/bin/pytest -v` | `19 passed` (`11` functional + `8` security) |
| **Godot Security Self-Test** | `Godot --headless --path game --script res://scripts/core/security_self_test.gd` | `GODOT_SECURITY_SELF_TEST_PASS` (exit `0`) |
| **Godot Headless Check** | `Godot --headless --path game --quit` | Exit `0` |
| **OWASP MASVS Static Checks** | `scripts/security-audit.sh` | `MASVS-STORAGE-1`, `MASVS-NETWORK-1`, `MASVS-PLATFORM-1`, `MASVS-CODE-2` all `PASS` |
| **Terraform Format & Validate** | `terraform -chdir=infra/oci/terraform fmt -check && validate` | `Success! The configuration is valid.` |
| **Docker Compose Validation** | `docker compose --env-file .env.example -f ... config -q` (all 4 stacks) | Exit `0` on all 4 stacks |
| **Git Hygiene** | `git ls-files` sensitive pattern scan | `0` secrets, keystores, `.env`, or `.tfstate` tracked |
| **Checkov (Infra + CI/CD)** | `checkov -d infra` & `checkov -d .github/workflows` | `14 passed, 0 failed, 2 skipped` (infra); `111+ passed, 0 failed` (workflows) |
| **Trivy (Config + FS)** | `trivy config infra` & `trivy fs --scanners vuln,misconfig,secret .` | `0` vulnerabilities, `0` misconfigurations, `0` secrets |
| **Strict Consolidated Gate** | `./scripts/security-audit.sh --strict` | **`PASS: 19 | FAIL: 0 | SKIP: 0`** |

### 5.2 Live OCI Production Verification (`https://143.47.116.241.nip.io`)

Verified after redeploying the hardened stack on `app-vm` (`143.47.116.241`, `APP_ENV=production`, `ENABLE_API_DOCS=false`, `TRUST_PROXY_HEADERS=true`, `CORS_ALLOWED_ORIGINS=https://143.47.116.241.nip.io`):

- **Container health:** `compose-api-1` and `compose-caddy-1` (`app-vm`) and `compose-postgres-1` (`data-vm`, `10.0.1.239:5432`) all `healthy`.
- **Smoke test (`./infra/oci/smoke-test.sh https://143.47.116.241.nip.io`):** Passed `/health/live`, `/health/ready`, `/v1/catalog`, `/v1/auth/guest`, `/v1/auth/pair`, `GET /v1/saves/me`, and `PUT /v1/saves/me`.
- **Live HTTP security headers (`GET /health/live` -> `HTTP/2 200`):**
  - `strict-transport-security: max-age=31536000; includeSubDomains`
  - `x-content-type-options: nosniff`
  - `x-frame-options: DENY`
  - `permissions-policy: geolocation=(), camera=(), microphone=()`
  - `content-security-policy: default-src 'none'; frame-ancestors 'none'; base-uri 'none'`
  - `cross-origin-opener-policy: same-origin` & `cross-origin-resource-policy: same-origin`
  - `x-correlation-id` & `x-request-id` present; `Server` and `X-Powered-By` stripped.
- **Disabled OpenAPI docs in production:** `GET /docs` returned `404`.
- **Auth cache prevention & LGPD erasure:** `POST /v1/auth/guest` returned `Cache-Control: no-store` and `Pragma: no-cache`; `DELETE /v1/auth/me` returned `204` and immediately revoked the token (`GET /v1/saves/me` returned `401`).

---

## 6. Pre-Production & Store Release Checklist

- [ ] **Custom Production Domain:** Point a dedicated domain DNS `A` record to `143.47.116.241` and update `DOMAIN_NAME`, `CORS_ALLOWED_ORIGINS`, `TRUSTED_HOSTS`, and `SaveSync.DEFAULT_BACKEND_URL` if moving off `nip.io`.
- [ ] **Android Release Signing:** Generate a production release keystore stored outside the repository (or Google Play App Signing) and export with `export_presets.cfg` release credentials (never commit `.keystore` or release passwords).
- [ ] **Encrypted Postgres Cron Backup:** Ensure `OCI_BACKUP_BUCKET`, `OCI_BACKUP_NAMESPACE`, and `BACKUP_ENCRYPTION_KEY` are configured in `.env` on `data-vm` with `infra/oci/backup-postgres.sh` scheduled in `cron`.
- [ ] **Google Play Data Safety / Family Policy:** Document guest device identifier + optional cross-device cloud save sync and in-app **Delete Cloud Account (`DELETE /v1/auth/me`)** support.
