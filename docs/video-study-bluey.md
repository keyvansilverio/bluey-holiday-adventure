# Video Study: Bluey: The Videogame — Episode 1 ("Holidays" / "Férias!")

This document captures the visual, structural, and gameplay patterns observed from the Bluey game study to guide our Godot 4 implementation.

## Visual & Diorama Style

- **2.5D Side-Scrolling Diorama**: Warm pastel walls, rounded furniture silhouettes, cel-shaded materials (`DIFFUSE_TOON` / `SPECULAR_TOON`), and subtle dark ink outlines (`toon_outline.gdshader`).
- **Character Readability**:
  - Active player character wears a subtle bright-yellow ground ring (`#FFDE38`).
  - Heavy-outlined blocky/rounded cartoon proportions for Bluey, Bingo, Bandit, and Chilli.
  - Wearable dress-up hats (`princess_tiara`, `floral_hat`, `wizard_cone`, `camo_hat`, `bonnet`) visibly attach to the character's head.
- **UI & Guidance**:
  - Top-left rounded objective pill showing current target items with green checkmarks as each item is completed.
  - Floating yellow downward arrow above quest targets / collectibles.
  - Hexagonal dark-blue prompt badge (`E` / `Interagir`) on nearby interactables.
  - Bottom dark translucent subtitle bar (`Speaker: line`) supporting instant `pt-BR` / `en-US` switching.
  - Bottom-left dark-blue hexagonal Sticker Book shortcut button.

## Episode 1 Flow & Beats

1. **Bedroom Wake-up & Sticker Book Intro**: Bluey & Bingo wake Bandit and Chilli; Chilli asks them to tidy up the escaped "Zoo" toys before starting games.
2. **Playroom & Living Room Zoo Cleanup**: Locate and pick up the 5 Zoo Critters (`lion`, `penguin`, `monkey`, `spider`, `duck`) with bilingual quips.
3. **Keepy Uppy Transition**: Playroom keepy-uppy kicks off ("Outro 3 toques!"), balloon drifts outside into the Backyard (Poinciana blossoms, veranda stairs, sandbox), then floats up into the Upstairs Nursery window.
4. **Upstairs Nursery Teamwork Puzzle**: Push the lighter Stripey Box aside, then team up with the companion character to push the heavy Baby Pram (`requires_teamwork = true`) blocking the corner.
5. **80s Bandit Photo & Treasure Map Reveal**: Recover the balloon and Bandit's 80s photo, unlocking Treasure Map Piece 1/3 (`bandit`), the `balloon_red` sticker, and the standalone `keepy_uppy` minigame.

## Keepy Uppy Minigame Notes

- Clear 2.5D depth cue: dark ground shadow decal projected directly at `y = 0` beneath the floating red balloon, paired with a small downward yellow indicator arrow above it.
- Cozy progression from Playroom to Backyard as the player's streak climbs past 5 bops, with gentle air breeze drift.
