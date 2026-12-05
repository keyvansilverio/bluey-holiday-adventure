#!/usr/bin/env bash
# Daily encrypted PostgreSQL backup (Bluey: Holiday Adventure) with optional OCI Object Storage upload
set -euo pipefail
umask 077

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-${ROOT_DIR}/infra/compose/docker-compose.oci.yml}"
BACKUP_DIR="${BACKUP_DIR:-/data/backups}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-14}"

if [[ -f "${ROOT_DIR}/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
elif [[ -f "${ROOT_DIR}/infra/compose/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/infra/compose/.env"
  set +a
fi

POSTGRES_USER="${POSTGRES_USER:-bluey}"
POSTGRES_DB="${POSTGRES_DB:-bluey_adventure}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "${BACKUP_DIR}"
chmod 700 "${BACKUP_DIR}"

RAW_FILE="${BACKUP_DIR}/bluey_adventure_${TIMESTAMP}.sql.gz"
TARGET_FILE="${RAW_FILE}"

echo "==> Creating compressed pg_dump for ${POSTGRES_DB}..."
docker compose -f "${COMPOSE_FILE}" exec -T postgres \
  pg_dump -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" --clean --if-exists | gzip > "${RAW_FILE}"

if [[ -n "${BACKUP_ENCRYPTION_KEY:-}" ]]; then
  echo "==> Encrypting backup with AES-256-CBC..."
  ENC_FILE="${RAW_FILE}.enc"
  openssl enc -aes-256-cbc -salt -pbkdf2 -pass env:BACKUP_ENCRYPTION_KEY -in "${RAW_FILE}" -out "${ENC_FILE}"
  rm -f "${RAW_FILE}"
  TARGET_FILE="${ENC_FILE}"
fi

if command -v oci >/dev/null 2>&1 && [[ -n "${OCI_BACKUP_BUCKET:-}" ]]; then
  echo "==> Uploading $(basename "${TARGET_FILE}") to OCI Object Storage bucket ${OCI_BACKUP_BUCKET}..."
  NS_ARG=()
  if [[ -n "${OCI_BACKUP_NAMESPACE:-}" ]]; then
    NS_ARG=(--namespace-name "${OCI_BACKUP_NAMESPACE}")
  fi
  oci os object put \
    "${NS_ARG[@]}" \
    --bucket-name "${OCI_BACKUP_BUCKET}" \
    --file "${TARGET_FILE}" \
    --name "postgres/$(basename "${TARGET_FILE}")" \
    --force
else
  echo "==> OCI CLI or OCI_BACKUP_BUCKET not configured; keeping local backup at ${TARGET_FILE}"
fi

echo "==> Pruning local backups older than ${RETENTION_DAYS} days..."
find "${BACKUP_DIR}" -type f -name 'bluey_adventure_*' -mtime +"${RETENTION_DAYS}" -delete
echo "==> Backup completed: ${TARGET_FILE}"
