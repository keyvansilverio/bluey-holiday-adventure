#!/usr/bin/env bash
# Consolidated continuous verification & security audit (AppSec, OWASP API/MASVS, SAST, SCA, IaC)
# Usage: ./scripts/security-audit.sh [--strict]
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STRICT_MODE="${1:-}"

PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0
SUMMARY_LINES=()

record_pass() {
  local name="$1"
  local detail="${2:-}"
  PASS_COUNT=$((PASS_COUNT + 1))
  SUMMARY_LINES+=("$(printf '[PASS] %-46s %s' "$name" "$detail")")
}

record_fail() {
  local name="$1"
  local detail="${2:-}"
  FAIL_COUNT=$((FAIL_COUNT + 1))
  SUMMARY_LINES+=("$(printf '[FAIL] %-46s %s' "$name" "$detail")")
}

record_skip() {
  local name="$1"
  local reason="${2:-tool not installed}"
  if [[ "$STRICT_MODE" == "--strict" ]]; then
    FAIL_COUNT=$((FAIL_COUNT + 1))
    SUMMARY_LINES+=("$(printf '[FAIL] %-46s (strict: %s)' "$name" "$reason")")
  else
    SKIP_COUNT=$((SKIP_COUNT + 1))
    SUMMARY_LINES+=("$(printf '[SKIP] %-46s (%s)' "$name" "$reason")")
  fi
}

run_step() {
  local name="$1"
  local workdir="$2"
  shift 2
  echo ""
  echo "========================================================================"
  echo "==> ${name}"
  echo "========================================================================"
  if (cd "$workdir" && "$@"); then
    record_pass "$name"
  else
    record_fail "$name"
  fi
}

resolve_api_bin() {
  local tool="$1"
  if [[ -x "${ROOT_DIR}/services/api/.venv/bin/${tool}" ]]; then
    echo "${ROOT_DIR}/services/api/.venv/bin/${tool}"
    return 0
  elif command -v "$tool" >/dev/null 2>&1; then
    command -v "$tool"
    return 0
  fi
  return 1
}

resolve_godot_bin() {
  if [[ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]]; then
    echo "/Applications/Godot.app/Contents/MacOS/Godot"
    return 0
  elif command -v godot >/dev/null 2>&1; then
    command -v godot
    return 0
  fi
  return 1
}

echo "Bluey: Holiday Adventure — Security Audit & Continuous Verification"
echo "Workspace: ${ROOT_DIR}"

# 1. Backend Lint (ruff)
if RUFF_BIN="$(resolve_api_bin ruff)"; then
  run_step "Backend Lint (ruff)" "${ROOT_DIR}/services/api" \
    "$RUFF_BIN" check app tests alembic
else
  record_skip "Backend Lint (ruff)" "ruff not found"
fi

# 2. Backend SAST (bandit)
if BANDIT_BIN="$(resolve_api_bin bandit)"; then
  run_step "Backend SAST (bandit -ll)" "${ROOT_DIR}/services/api" \
    "$BANDIT_BIN" -r app -ll
else
  record_skip "Backend SAST (bandit -ll)" "install via .venv/bin/pip install bandit"
fi

# 3. Backend SCA (pip-audit)
if PIP_AUDIT_BIN="$(resolve_api_bin pip-audit)"; then
  run_step "Backend SCA (pip-audit)" "${ROOT_DIR}/services/api" \
    "$PIP_AUDIT_BIN"
else
  record_skip "Backend SCA (pip-audit)" "install via .venv/bin/pip install pip-audit"
fi

# 4. Backend Security & Full Test Suites (pytest)
if PYTEST_BIN="$(resolve_api_bin pytest)"; then
  if [[ -f "${ROOT_DIR}/services/api/tests/test_security.py" ]]; then
    run_step "Backend Security Tests (pytest)" "${ROOT_DIR}/services/api" \
      "$PYTEST_BIN" -v tests/test_security.py
  else
    record_fail "Backend Security Tests (pytest)" "tests/test_security.py missing"
  fi
  run_step "Backend Full Test Suite (pytest)" "${ROOT_DIR}/services/api" \
    "$PYTEST_BIN" -v
else
  record_skip "Backend Tests (pytest)" "pytest not found"
fi

# 5. Godot 4 Headless Project & Security Self-Test
if GODOT_BIN="$(resolve_godot_bin)"; then
  if [[ -f "${ROOT_DIR}/game/scripts/core/security_self_test.gd" ]]; then
    run_step "Godot Security Self-Test" "${ROOT_DIR}" \
      "$GODOT_BIN" --headless --path "${ROOT_DIR}/game" --script res://scripts/core/security_self_test.gd
  elif [[ -f "${ROOT_DIR}/game/scripts/tests/security_self_test.gd" ]]; then
    run_step "Godot Security Self-Test" "${ROOT_DIR}" \
      "$GODOT_BIN" --headless --path "${ROOT_DIR}/game" --script res://scripts/tests/security_self_test.gd
  else
    record_skip "Godot Security Self-Test" "security_self_test.gd not present"
  fi
  run_step "Godot 4 Headless Check" "${ROOT_DIR}" \
    "$GODOT_BIN" --headless --path "${ROOT_DIR}/game" --quit
else
  record_skip "Godot 4 Headless Check" "Godot binary not found"
fi

# 6. OWASP MASVS Static Mobile Checks (Godot Android)
echo ""
echo "========================================================================"
echo "==> OWASP MASVS Static Mobile Checks"
echo "========================================================================"
SAVE_SYNC_FILE="${ROOT_DIR}/game/scripts/autoload/save_sync.gd"
EXPORT_PRESETS_FILE="${ROOT_DIR}/game/export_presets.cfg"

if [[ -f "$SAVE_SYNC_FILE" ]] && grep -q 'open_encrypted_with_pass' "$SAVE_SYNC_FILE"; then
  echo "[OK] MASVS-STORAGE-1: local save/cloud metadata encrypted via open_encrypted_with_pass"
  record_pass "MASVS-STORAGE-1 (Encrypted save storage)"
else
  echo "[ERROR] MASVS-STORAGE-1: open_encrypted_with_pass missing in save_sync.gd"
  record_fail "MASVS-STORAGE-1 (Encrypted save storage)"
fi

if [[ -f "$SAVE_SYNC_FILE" ]] && grep -q 'https://' "$SAVE_SYNC_FILE" && grep -qE '(localhost|127\.0\.0\.1)' "$SAVE_SYNC_FILE"; then
  echo "[OK] MASVS-NETWORK-1: backend URL validator enforces HTTPS (with loopback dev allowance)"
  record_pass "MASVS-NETWORK-1 (HTTPS URL validation)"
else
  echo "[ERROR] MASVS-NETWORK-1: HTTPS backend URL validation missing in save_sync.gd"
  record_fail "MASVS-NETWORK-1 (HTTPS URL validation)"
fi

if [[ -f "$EXPORT_PRESETS_FILE" ]] \
  && grep -q 'architectures/arm64-v8a=true' "$EXPORT_PRESETS_FILE" \
  && grep -q 'package/signed=true' "$EXPORT_PRESETS_FILE" \
  && ! grep -qE 'permissions/(camera|record_audio|access_fine_location|write_external_storage|read_external_storage)=true' "$EXPORT_PRESETS_FILE"; then
  echo "[OK] MASVS-PLATFORM-1: Android preset signed arm64-v8a with least-privilege permissions"
  record_pass "MASVS-PLATFORM-1 (Android least-privilege)"
else
  echo "[ERROR] MASVS-PLATFORM-1: export_presets.cfg missing arm64-v8a/signed or has excess permissions"
  record_fail "MASVS-PLATFORM-1 (Android least-privilege)"
fi

if grep -rnE '(print|push_warning|push_error)\([^)]*(access_token|jwt|password|secret|authorization|family_code)' "${ROOT_DIR}/game/scripts" >/dev/null 2>&1; then
  echo "[ERROR] MASVS-CODE-2: possible token/secret logging detected in game/scripts"
  record_fail "MASVS-CODE-2 (No secret logs in GDScript)"
else
  echo "[OK] MASVS-CODE-2: zero token/secret logs detected in game/scripts"
  record_pass "MASVS-CODE-2 (No secret logs in GDScript)"
fi

# 7. Terraform Formatting & Validation (OCI Always Free)
if command -v terraform >/dev/null 2>&1; then
  run_step "Terraform Format Check" "${ROOT_DIR}" \
    terraform -chdir=infra/oci/terraform fmt -check
  run_step "Terraform Validate" "${ROOT_DIR}" \
    bash -c 'terraform -chdir=infra/oci/terraform init -backend=false >/dev/null && terraform -chdir=infra/oci/terraform validate'
else
  record_skip "Terraform Format & Validate" "terraform not installed"
fi

# 8. Docker Compose Manifest Validation
if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  run_step "Docker Compose Config (all 4 stacks)" "${ROOT_DIR}" \
    bash -c '
      set -e
      docker compose --env-file .env.example -f infra/compose/docker-compose.yml config -q
      docker compose --env-file .env.example -f infra/compose/docker-compose.oci.yml config -q
      docker compose --env-file .env.example -f infra/compose/docker-compose.oci-app.yml config -q
      docker compose --env-file .env.example -f infra/compose/docker-compose.oci-data.yml config -q
    '
else
  record_skip "Docker Compose Config" "docker compose not installed"
fi

# 9. Git Hygiene (Sensitive files not tracked)
echo ""
echo "========================================================================"
echo "==> Git Secrets & Sensitive Files Hygiene"
echo "========================================================================"
TRACKED_SENSITIVE="$(git -C "${ROOT_DIR}" ls-files | grep -E '(^|/)\.env$|\.(pem|key|jks|keystore|tfstate|tfstate\.backup)$|terraform\.tfvars$' || true)"
if [[ -z "$TRACKED_SENSITIVE" ]]; then
  echo "[OK] No secrets, keystores, or tfstate files tracked in Git"
  record_pass "Git Hygiene (No tracked secrets/tfstate)"
else
  echo "[ERROR] Sensitive files tracked in Git:"
  echo "$TRACKED_SENSITIVE"
  record_fail "Git Hygiene (No tracked secrets/tfstate)"
fi

# 10. IaC SAST (Checkov)
if command -v checkov >/dev/null 2>&1; then
  run_step "IaC SAST (checkov infra)" "${ROOT_DIR}" \
    checkov -d infra --skip-path terraform.tfvars --compact --quiet
  run_step "CI/CD SAST (checkov .github/workflows)" "${ROOT_DIR}" \
    checkov -d .github/workflows --compact --quiet
else
  record_skip "IaC SAST (checkov)" "checkov not installed"
fi

# 11. IaC & Repo Scan (Trivy)
if command -v trivy >/dev/null 2>&1; then
  run_step "IaC Scan (trivy config infra)" "${ROOT_DIR}" \
    trivy config infra --exit-code 1 --severity HIGH,CRITICAL
  run_step "FS Vuln/Misconfig/Secret Scan (trivy fs)" "${ROOT_DIR}" \
    trivy fs --scanners vuln,misconfig,secret --skip-dirs services/api/.venv --skip-dirs game/.godot --skip-dirs build --exit-code 1 --severity HIGH,CRITICAL .
else
  record_skip "IaC & FS Scan (trivy)" "trivy not installed"
fi

echo ""
echo "========================================================================"
echo "SECURITY AUDIT & VERIFICATION SUMMARY"
echo "========================================================================"
for line in "${SUMMARY_LINES[@]}"; do
  echo "$line"
done
echo "------------------------------------------------------------------------"
echo "PASS: ${PASS_COUNT} | FAIL: ${FAIL_COUNT} | SKIP: ${SKIP_COUNT}"
echo "========================================================================"

if [[ "$FAIL_COUNT" -gt 0 ]]; then
  exit 1
fi
exit 0
