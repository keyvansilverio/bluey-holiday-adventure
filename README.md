# Bluey Holiday Adventure

A family-friendly 2.5D/3D diorama adventure and minigame collection built with **Godot 4.7.2 (`GL Compatibility`)** for **Android ARM64 (`arm64-v8a`)** tablets (tuned for Galaxy Tab S8+ 16:10 `1400x876`), paired with an optional **FastAPI + PostgreSQL** cloud save backend deployable on **Oracle Cloud Infrastructure (OCI Always Free)**.

## Features (Milestone 1)

- **Episode 1: "Férias!" ("Holidays")** — Explore the cel-shaded Heeler House (Parents' Bedroom, Playroom, Living Room, Upstairs Nursery) and Backyard:
  - Gather the 5 escaped Zoo Critters (`lion`, `penguin`, `monkey`, `spider`, `duck`)
  - Play the Keepy Uppy story beat in the Playroom & Backyard
  - Solve the Upstairs Nursery teamwork puzzle with Companion AI (Stripey Box + heavy Baby Pram)
  - Discover Bandit's 80s photo and Treasure Map Piece 1/3
- **Standalone Minigame: Keepy Uppy** — Playroom-to-Backyard progression, shadow decal for crisp 2.5D depth perception, streak counter, and persistent high score.
- **Sticker Book & Dress-Up** — Double-page scrapbook with 3-piece Treasure Map, Episode Memory Polaroids, Location Fast-Travel, 4×5 Collectible Grid (`0..3`), unlockable stickers, and wearable hats (`none`, `princess_tiara`, `floral_hat`, `wizard_cone`, `camo_hat`, `bonnet`).
- **Bilingual (`pt-BR` / `en-US`)** — Switchable at any time across menus, HUD objectives, and dialogue subtitles.
- **Touch + Bluetooth Gamepad** — Virtual thumbstick + cartoon action buttons auto-fade when a gamepad is used.
- **Offline-First + Cloud Sync** — Local JSON save (`user://bluey_save_v1.json`) with optional family-code cloud sync (`SaveSync`).

## Project Structure

- `game/` — Godot 4.7.2 project (`project.godot`, `export_presets.cfg`, `shaders/`, `scripts/`, `scenes/`, `data/`)
- `services/api/` — FastAPI + SQLAlchemy + PyJWT backend & `pytest` suite
- `infra/` — Docker Compose (local & OCI Caddy+API+Postgres) and Terraform for OCI Always Free
- `docs/` — Video study notes, architecture overview, and OCI deployment guide

## Building & Running

### Headless Godot Check
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --quit
```

### Android ARM64 APK Export
```bash
ANDROID_HOME=~/Library/Android/sdk \
JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home \
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --export-debug "Android" build/bluey-holiday-adventure-debug.apk
```

### Backend Tests
```bash
cd services/api
.venv/bin/pytest -v
```
