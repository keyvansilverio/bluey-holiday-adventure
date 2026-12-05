# Architecture Overview

## Client (`game/`)

- **Engine**: Godot 4.7.2 (`GL Compatibility` renderer), viewport `1400x876` (`canvas_items` / `expand`, landscape).
- **Autoload Singletons** (`game/scripts/autoload/`):
  - `GameState`: Central reactive state (`language`, `active_character`, `equipped_hats`, `unlocked_locations`, `map_pieces`, `completed_episodes`, `unlocked_minigames`, `collectibles`, `unlocked_stickers`, `minigame_high_scores`, `current_objective`) and save dictionary serialization/merging.
  - `SaveSync`: Offline-first persistence to `user://bluey_save_v1.json` plus non-blocking `HTTPRequest` synchronization against `/v1/auth/guest`, `/v1/auth/pair`, `GET /v1/saves/me`, and `PUT /v1/saves/me`.
  - `AudioManager`: Runtime procedural `AudioStreamWAV` synthesizer (`jump`, `bop`, `pickup`, `drop`, `push`, `sparkle`, `ui_click`, `fanfare`, `oops`) with an 8-player pool so zero external audio assets are required.
  - `SceneRouter`: Centralized scene navigation across `MainMenu`, `EpisodeTitleCard`, `EpisodeComplete`, `StickerBook` overlay, all 5 location/episode scenes (`heeler_house`, `playground`, `chattermax_episode`, `creek_treasure`, `beach_freeroam`), and all 4 minigame scenes (`keepy_uppy`, `ground_is_lava`, `chattermax_chase`, `magic_xylophone`).
- **Reusable 2.5D Core** (`game/scripts/core/`):
  - `CharacterVisual`: Procedural cel-shaded cartoon dog builder (`bluey`, `bingo`, `bandit`, `chilli`) with active yellow ground ring, walk/jump/tail animation, and wearable hat mount.
  - `PlayerController`: `CharacterBody3D` 2.5D controller combining keyboard/gamepad `Input` actions with `virtual_move_vector` for touch joysticks, interaction sensor, and push physics.
  - `CompanionAI`: Family follower that navigates to assist on `PushableObject`s marked `requires_teamwork = true`.
  - `Interactable` & `PushableObject`: Shared quest/object interaction and teamwork push building blocks.
  - `CameraDiorama`: Clamped smooth side/2.5D follow camera.

## Backend & OCI Always Free Infra (`services/api/`, `infra/`)

- **FastAPI + SQLAlchemy 2.0 + PostgreSQL** (SQLite in `pytest`) exposing `/health/live`, `/health/ready`, `/v1/auth/guest`, `/v1/auth/pair`, `/v1/saves/me`, and `/v1/catalog`.
- **Conflict-Safe Monotonic Merge**: Server merges incoming saves by taking set unions for unlocked episodes/locations/minigames/stickers/map pieces, `max()` per key for collectibles and minigame high scores, and latest-wins for preferences (`language`, `active_character`, `equipped_hats`).
- **OCI Always Free Infrastructure (`compara-food` parity)**:
  - Terraform (`infra/oci/terraform/`) constrained by strict Always Free variable validations (`micro_dual` 2× `VM.Standard.E2.1.Micro` or `ampere_single` `VM.Standard.A1.Flex` up to 4 OCPUs / 24 GB RAM / 50–100 GB volumes).
  - Docker Compose (`infra/compose/`) with Caddy TLS reverse proxy, FastAPI service, and PostgreSQL, plus encrypted `pg_dump` backups (`infra/oci/backup-postgres.sh`) to OCI Object Storage (20 GB Always Free tier) and CI/security verification (`scripts/security-audit.sh`, `.github/workflows/ci.yml`).
