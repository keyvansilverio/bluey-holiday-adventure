#!/usr/bin/env bash
# Post-deploy smoke test for Bluey: Holiday Adventure Cloud Save API (local or OCI HTTPS)
set -euo pipefail

BASE_URL="${1:-http://localhost:8000}"
echo "==> Running smoke test against ${BASE_URL}..."

curl -fsS "${BASE_URL}/health/live" | grep -q '"ok"'
echo "OK /health/live"

curl -fsS "${BASE_URL}/health/ready" | grep -q '"ready"'
echo "OK /health/ready"

curl -fsS "${BASE_URL}/v1/catalog" | python3 -c '
import sys, json
d = json.load(sys.stdin)
assert len(d["episodes"]) == 4
assert len(d["locations"]) == 5
assert len(d["minigames"]) == 4
assert len(d["collectible_types"]) == 4
'
echo "OK /v1/catalog"

AUTH_JSON="$(curl -fsS -X POST "${BASE_URL}/v1/auth/guest" \
  -H 'Content-Type: application/json' \
  -d '{"device_id":"smoke-test-tab-s8","platform":"android"}')"
TOKEN="$(python3 -c 'import sys,json; print(json.loads(sys.argv[1])["access_token"])' "$AUTH_JSON")"
FAMILY_CODE="$(python3 -c 'import sys,json; print(json.loads(sys.argv[1])["family_code"])' "$AUTH_JSON")"
echo "OK /v1/auth/guest (family_code=${FAMILY_CODE})"

PAIR_JSON="$(curl -fsS -X POST "${BASE_URL}/v1/auth/pair" \
  -H 'Content-Type: application/json' \
  -d "{\"device_id\":\"smoke-test-phone\",\"family_code\":\"${FAMILY_CODE}\"}")"
TOKEN_B="$(python3 -c 'import sys,json; print(json.loads(sys.argv[1])["access_token"])' "$PAIR_JSON")"
echo "OK /v1/auth/pair"

curl -fsS "${BASE_URL}/v1/saves/me" \
  -H "Authorization: Bearer ${TOKEN}" | grep -q '"version"'
echo "OK GET /v1/saves/me"

curl -fsS -X PUT "${BASE_URL}/v1/saves/me" \
  -H "Authorization: Bearer ${TOKEN_B}" \
  -H 'Content-Type: application/json' \
  -d '{"base_version":0,"payload":{"language":"pt-BR","active_character":"bluey","equipped_hats":{"bluey":"princess_tiara","bingo":"none","bandit":"none","chilli":"none"},"unlocked_locations":["heeler_house","backyard"],"map_pieces":["bandit"],"completed_episodes":["ep1_holidays"],"unlocked_minigames":["keepy_uppy"],"collectibles":{"heeler_house_books":1},"unlocked_stickers":["balloon_red"],"minigame_high_scores":{"keepy_uppy":10}}}' \
  | python3 -c '
import sys, json
d = json.load(sys.stdin)
assert d["version"] >= 1
assert "ep1_holidays" in d["payload"]["completed_episodes"]
assert "balloon_red" in d["payload"]["unlocked_stickers"]
'
echo "OK PUT /v1/saves/me (monotonic merge)"

echo "==> Smoke test finished successfully!"
