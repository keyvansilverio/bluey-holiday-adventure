# Bluey Holiday Adventure

A family-friendly **2.5D Cozy Console Edition** adventure and minigame collection built with **Godot 4.7.2 (`GL Compatibility`)** for **Android ARM64 (`arm64-v8a`)** tablets (tuned for Galaxy Tab S8+ 16:10 `1400x876`), paired with an optional **FastAPI + PostgreSQL** cloud save backend deployable strictly within **Oracle Cloud Infrastructure (OCI) Always Free** limits.

![Bluey Holiday Adventure Main Menu](docs/media/main-menu.png)

## Gameplay Demos

| 2.5D Exploration, Stride Animation & Jumping | Character Select, 3D Hats & Family Switching |
| :---: | :---: |
| ![Walk and Explore Demo](docs/media/demo-walk-explore.gif) | ![Character Select Demo](docs/media/demo-char-select.gif) |

## Screenshots

| Home Screen | Character Select & Hats |
| :---: | :---: |
| ![Main Menu](docs/media/main-menu.png) | ![Character Select](docs/media/character-select.png) |

| Heeler House (Autonomous Family AI) | Playroom Exploration & Paw Carry |
| :---: | :---: |
| ![Heeler House Family](docs/media/heeler-house-family.png) | ![Playroom Carry](docs/media/playroom-carry.png) |

| Double-Page Sticker Book |
| :---: |
| ![Sticker Book](docs/media/sticker-book.png) |

## Features

- **2.5D Cozy Console Visuals & Expressive Animations**:
  - Hand-painted TV-cartoon `QuadMesh` (`18x22`) character rigs driven by `cartoon_character.gdshader` for expressive leg strides, tail wags, arm/ear bounce, jump/land squash, talking animation, and footstep dust puffs.
  - **Paw-Carry & Realistic Pushing**: Characters visibly hold Zoo plushies, strawberries, duckies, flowers, rubbish, and the Magic Xylophone in their paws (`set_carried_item`) and lean into heavy teamwork pushes.
  - **Autonomous Non-Jumping Family AI (`FamilyNPC`)**: Bandit, Chilli, Bingo/Bluey, Muffin, Uncle Rad, and Granddad Mort roam independently across room patrol routes, chat with heart/music emotes, and assist heavy pushes without synced player jumps or floating head dots.
  - **Cozy Queenslander Interiors & Full-Screen Scenery**: VJ-paneled walls, French glass windows framing sunlit outdoor painted horizons (`BackdropDiorama`), honey-oak floors, patterned rugs, and foreground framing props filling 100% of the 16:10 viewport.
  - **2.5D Illustrated Character Select & Dress-Up Hats**: Play as Bluey, Bingo, Bandit, or Chilli with distinct cozy traits and wearable hats (`none`, `princess_tiara`, `floral_hat`, `wizard_cone`, `camo_hat`, `bonnet`).
  - **360° Dynamic Floating Thumbstick + Switch Controls**: Smooth 360° left-half thumbstick with touch/mouse deduplication, contextual action button (`Pegar`, `Falar`, `Empurrar`, `Usar`), Jump button, and automatic Bluetooth gamepad detection.
- **4 Complete Story Episodes + Sunset Beach Free-Roam**:
  - **Episode 1 — "Férias!" ("Holidays!")** (`heeler_house.tscn`): Gather the 5 escaped Zoo Critters, play Keepy Uppy from the Playroom to the Backyard, solve the Upstairs Nursery teamwork puzzle (Stripey Box + heavy Baby Pram), and recover Bandit's 80s photo + Treasure Map Piece 1/3 (`bandit`).
  - **Episode 2 — "Resgate!" ("Rescue!")** (`playground.tscn`): Climb Slide Hill for a Piggyback Scan, cross the Ground is Lava dress-up zone with spring-rider frog bounce pads, try on hats at the Dress-Up Box, and rescue Princess Muffin at Castle Fort to earn Map Piece 2/3 (`stripe`).
  - **Episode 3 — "Chattermax!"** (`chattermax_episode.tscn`): Shut off backyard sprinklers to rescue Uncle Rad, complete Chattermax's 3-prompt fetch chain (Kitchen Strawberries, Bathroom rising-water Rubber Ducky, Back Deck blooming Flower), spot the blue decoy in the upstairs cupboard, catch real red Chattermax, and earn Map Piece 3/3 (`rad`).
  - **Episode 4 — "Tesouro!" ("Treasure!")** (`creek_treasure.tscn`): Master the Magic Xylophone freeze/tail-unfreeze with Granddad Mort, gather expedition supplies, cross the Creek stepping stones, fend off mosquitoes with Bug Spray, clean up 5 rubbish items to turn the creek crystal blue, push the Giant Boulder co-op, and dig up **Power Bloke**.
  - **Sunset Beach Free-Roam** (`beach_freeroam.tscn`): Golden-hour beach exploration with animated waves, sandcastle, palm trees, and 12 collectibles (`3x` books, toys, nature, popsicles).
- **4 Standalone Minigames**:
  - **Keepy Uppy** (`keepy_uppy.tscn`) — Playroom-to-Backyard balloon juggling with 2.5D ground shadow & streak tracking.
  - **Ground is Lava** (`ground_is_lava.tscn`) — Multi-tier platforming, spring-frog bounce pads, and star checkpoints.
  - **Chattermax Chase** (`chattermax_chase.tscn`) — Timed furniture arena chase avoiding blue decoys.
  - **Magic Xylophone** (`magic_xylophone.tscn`) — Freeze nearby family members and tap tails to unfreeze for bonus combos.
- **Sticker Book & Dress-Up** (`sticker_book.tscn`): Double-page scrapbook with 3-piece Treasure Map, all 4 playable Episode Memory Polaroids, 5 Location Fast-Travel tabs, 4×5 live `X/3` Collectible Grid, and unlockable stickers.
- **Bilingual (`pt-BR` / `en-US`)**, **Touch + Bluetooth Gamepad**, and **Offline-First + OCI Cloud Sync** (`user://bluey_save_v1.json` + `SaveSync`).

## Project Structure

- `game/` — Godot 4.7.2 project (`project.godot`, `export_presets.cfg`, `shaders/`, `scripts/`, `scenes/`, `data/`)
- `services/api/` — FastAPI + SQLAlchemy 2.0 + PyJWT + Alembic backend & `pytest` suite
- `infra/` — Docker Compose (local dev & OCI Caddy + API + Postgres) and `compara-food`-parity OCI Always Free Terraform + encrypted PostgreSQL backup script
- `scripts/security-audit.sh` & `.github/workflows/ci.yml` — Automated Godot headless, pytest, Terraform, Docker Compose, and security audit checks
- `docs/` — Video study notes, architecture overview, and OCI Always Free deployment guide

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

### Galaxy Tab S8+ ARM64 Emulator Quickstart
```bash
./scripts/tab-s8-emulator.sh create   # Create/update Bluey_Tab_S8_Plus AVD (2800x1752, 340dpi, landscape)
./scripts/tab-s8-emulator.sh launch   # Boot AVD and wait for sys.boot_completed=1
./scripts/tab-s8-emulator.sh run      # Install & launch APK (builds automatically if missing)
./scripts/tab-s8-emulator.sh all      # Run create -> launch -> run in sequence
```

### Backend & Audit Checks
```bash
services/api/.venv/bin/pytest -v services/api/tests
./scripts/security-audit.sh
```
