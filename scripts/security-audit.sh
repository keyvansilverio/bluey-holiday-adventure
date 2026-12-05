#!/usr/bin/env bash
# Consolidated continuous verification & security audit (Backend, Godot 4, Docker Compose, OCI IaC)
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
  SUMMARY_LINES+=("$(printf '[PASS] %-44s %s' "$name" "$detail")")
}

record_fail() {
  local name="$1"
  local detail="${2:-}"
  FAIL_COUNT=$((FAIL_COUNT + 1))
  SUMMARY_LINES+=("$(printf '[FAIL] %-44s %s' "$name" "$detail")")
}

record_skip() {
  local name="$1"
  local reason="${2:-tool not installed}"
  if [[ "$STRICT_MODE" == "--strict" ]]; then
    FAIL_COUNT=$((FAIL_COUNT + 1))
    SUMMARY_LINES+=("$(printf '[FAIL] %-44s (strict: %s)' "$name" "$reason")")
  else
    SKIP_COUNT=$((SKIP_COUNT + 1))
    SUMMARY_LINES+=("$(printf '[SKIP] %-44s (%s)' "$name" "$reason")")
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

# 4. Backend Full Test Suite (pytest)
if PYTEST_BIN="$(resolve_api_bin pytest)"; then
  run_step "Backend Full Test Suite (pytest)" "${ROOT_DIR}/services/api" \
    "$PYTEST_BIN" -v
else
  record_skip "Backend Tests (pytest)" "pytest not found"
fi

# 5. Godot 4 Headless Project Check
if GODOT_BIN="$(resolve_godot_bin)"; then
  run_step "Godot 4 Headless Check" "${ROOT_DIR}" \
    "$GODOT_BIN" --headless --path "${ROOT_DIR}/game" --quit
else
  record_skip "Godot 4 Headless Check" "Godot binary not found"
fi

# 6. Terraform Formatting & Validation (OCI Always Free)
if command -v terraform >/dev/null 2>&1; then
  run_step "Terraform Format Check" "${ROOT_DIR}" \
    terraform -chdir=infra/oci/terraform fmt -check
  run_step "Terraform Validate" "${ROOT_DIR}" \
    bash -c 'terraform -chdir=infra/oci/terraform init -backend=false >/dev/null && terraform -chdir=infra/oci/terraform validate'
else
  record_skip "Terraform Format & Validate" "terraform not installed"
fi

# 7. Docker Compose Manifest Validation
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

# 8. Git Hygiene (Sensitive files not tracked)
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

# 9. IaC SAST (Checkov) - when installed
if command -v checkov >/dev/null 2>&1; then
  run_step "IaC SAST (checkov infra)" "${ROOT_DIR}" \
    checkov -d infra --skip-path terraform.tfvars --compact --quiet
  run_step "CI/CD SAST (checkov .github/workflows)" "${ROOT_DIR}" \
    checkov -d .github/workflows --compact --quiet
else
  record_skip "IaC SAST (checkov)" "checkov not installed"
fi

# 10. IaC & Repo Scan (Trivy) - when installed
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
