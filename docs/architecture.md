# Architecture Overview

## Client (`game/`)

- **Engine**: Godot 4.7.2 (`GL Compatibility` renderer), viewport `1400x876` (`canvas_items` / `expand`, landscape).
- **Autoload Singletons** (`game/scripts/autoload/`):
  - `GameState`: Central reactive state (`language`, `active_character`, `equipped_hats`, `unlocked_locations`, `map_pieces`, `completed_episodes`, `unlocked_minigames`, `collectibles`, `unlocked_stickers`, `minigame_high_scores`, `current_objective`) and save dictionary serialization/merging.
  - `SaveSync`: Offline-first persistence to `user://bluey_save_v1.json` plus non-blocking `HTTPRequest` synchronization against `/v1/auth/guest`, `/v1/auth/pair`, `GET /v1/saves/me`, and `PUT /v1/saves/me`.
  - `AudioManager`: Runtime procedural `AudioStreamWAV` synthesizer (`jump`, `bop`, `pickup`, `drop`, `push`, `sparkle`, `ui_click`, `fanfare`, `oops`) with an 8-player pool so zero external audio assets are required.
  - `SceneRouter`: Centralized scene navigation (`MainMenu`, `EpisodeTitleCard`, `HeelerHouse`, `KeepyUppy`, `EpisodeComplete`, and `StickerBook` overlay).
- **Reusable 2.5D Core** (`game/scripts/core/`):
  - `CharacterVisual`: Procedural cel-shaded cartoon dog builder with active ring, walk/jump/tail animation, and hat mount.
  - `PlayerController`: `CharacterBody3D` 2.5D controller combining keyboard/gamepad `Input` actions with `virtual_move_vector` for touch joysticks, interaction sensor, and push physics.
  - `CompanionAI`: Family follower that navigates to assist on `PushableObject`s marked `requires_teamwork = true`.
  - `Interactable` & `PushableObject`: Shared quest/object interaction and teamwork push building blocks.
  - `CameraDiorama`: Clamped smooth side/2.5D follow camera.

## Backend & Infra (`services/api/`, `infra/`)

- **FastAPI + SQLAlchemy 2.0 + PostgreSQL** (SQLite in `pytest`) exposing `/health/live`, `/health/ready`, `/v1/auth/guest`, `/v1/auth/pair`, `/v1/saves/me`, and `/v1/catalog`.
- **Conflict-Safe Monotonic Merge**: Server merges incoming saves by taking set unions for unlocked episodes/locations/minigames/stickers/map pieces, `max()` per key for collectibles and minigame high scores, and latest-wins for preferences (`language`, `active_character`, `equipped_hats`).
- **OCI Always Free Deployment**: Docker Compose with Caddy + API + Postgres provisioned via Terraform.
