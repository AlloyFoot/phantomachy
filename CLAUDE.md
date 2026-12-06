# Phantomachy

A local-multiplayer 2D platform fighter (up to 4 players on one keyboard), made in Godot for Hack Club Phantom. Players pick fighters, grab weapon crates, rack up damage % on each other, and knock each other out of the blast zone. Last fighter with stocks left wins.

## Working with me

- I'm a high-school programmer and I want to learn. **I write most of the code myself.** Give ideas, explanations, reviews or code to type in unless I clearly say "build it", "make the change" or "fix it for me".
- Explain *why*, not just *what*, and define Godot jargon the first time.
- Keep changes small and focused on what I asked. Don't refactor or rename things I didn't ask about.
- Don't commit or push unless I ask.

## Running it

- Godot **4.7** (installed at `/Applications/Godot.app`; command line: `/Applications/Godot.app/Contents/MacOS/Godot`).
- Open in the editor, or run from this folder: `Godot --path .`
- Quick error check without a window: `Godot --headless --path . --quit-after 300`
- The main scene is the character select screen (`ui/character_select.tscn`), which starts a match in `scenes/stages/main.tscn`.
- There's a Web export preset in `export_presets.cfg`.

## Controls

Each player's actions are named `p<N>_left`, `p<N>_right`, `p<N>_jump`, `p<N>_down`, `p<N>_shoot`, `p<N>_super` (N = 1 to 4) in the input map. Default keys (also listed in `Game.KEYS`):

| Player | Move / jump / down | Shoot | Super |
|---|---|---|---|
| P1 | W A S D | Q | E |
| P2 | Arrow keys | / | . |
| P3 | I J K L | U | O |
| P4 | T F G H | R | Y |

## Project layout

| Path | What it is |
|---|---|
| `game.gd` | `Game` autoload (global): player colors, key labels, fighter list, match `setup`, `stocks`, `match_started` flag |
| `main.gd` | Match scene script: spawns players from `Game.setup`, connects `eliminated`, shows results when one player is left |
| `player/player.gd` | Everything a fighter does: movement, jumping, shooting, shove, taking hits, knockback, hitstun, KO and respawn, supers (largest file) |
| `fighters/fighter_data.gd` + `*.tres` | `FighterData` resource and the 4 fighters' stats |
| `weapons/weapon_data.gd` + `*.tres` | `WeaponData` resource and the weapons (pistol, SMG, shotgun, sniper, minigun) |
| `weapons/bullet.gd` | Bullet movement and hits |
| `pickups/` | Weapon crates and the spawner that drops them |
| `scenes/stages/` | `main.tscn` (match), `colosseum.tscn` (stage), `blast_zone.gd` (KO area) |
| `camera/group_camera.gd` | Camera that follows all players and stays in bounds |
| `ui/hud.gd` | Damage %, stocks, weapon info, super meter, off-screen arrows, countdown, results screen |
| `ui/character_select.gd` | Join, pick fighters, start the match |
| `assets/art/characters/` | `SpriteFrames` for each fighter. The spritesheets themselves are made by `../make_sprites.py` |
| `addons/godot_super-wakatime/` | WakaTime time-tracking plugin. Don't modify. |

## How things work

- **Fighter stats:** `player.gd` has its own `@export` defaults, but `apply_fighter()` overwrites movement, jumps, gravity, `knockback_taken`, shove and hitbox values from the fighter's `FighterData` when the player spawns. **Tune a fighter in its `.tres` file**, not in `player.gd`. Values that aren't in `FighterData` (e.g. `knockback_base`, `knockback_scaling`, `hitstun_*`, accel/decel) are shared by everyone and live in `player.gd`.
- **Fighters:** Flint (all-rounder), Rush (speedster, takes more knockback), Snare (floater, 4 jumps), Tomb (heavyweight, takes less knockback).
- **Knockback** (`take_hit` in `player.gd`):
  `power = knockback_strength * (knockback_base + damage_percent * knockback_scaling) * knockback_taken`
  Hits launch at `launch_angle` unless the hit is weak (`knockback_strength * pellets < weak_hit_threshold`), which pushes straight sideways. Pellets from the same shotgun shot (same `shot_id`) stack. Hitstun is `hitstun_base + damage_percent * hitstun_scaling`.
  **Watch out:** `player/player.tscn` overrides some of `player.gd`'s defaults (currently `knockback_base = 1.2` and `launch_angle = 42`). The values in the scene are the ones the game actually uses, so check both files when tuning.
- **Supers:** the meter fills from damage dealt (`super_gain_dealt`) and taken (`super_gain_taken`). `do_super_attack()` picks the attack by fighter name.
- **KOs:** the blast zone calls `ko()` when a body leaves it, but only while `Game.match_started` is true. This guard stops fake KOs when the scene is torn down on rematch, so keep it.
- **Debug output:** `player.gd` prints hits, KOs and attacks to the console.

## Current state and known issues

- **Supers:** only Flint's (Frost Wave) is implemented. Rush (Blitz Slash), Tomb (Shield Quake) and Snare (Root Whip) are `pass` in `do_super_attack()`.
- **Warning:** `make_label(text, size)` in `ui/hud.gd` names a parameter `size`, which shadows a built-in `Control` property. It's harmless, but renaming it to `font_size` (as in `character_select.gd`) removes the warning.

## Conventions

- GDScript with tabs and static types where practical (`var x: float`, `:=`).
- Tunable values are `@export` vars or resources (`.tres`), not hard-coded numbers.
- Commit the `.uid` files next to scripts. `.godot/` is ignored.
- Change `project.godot` (input map, autoloads, settings) through the Godot editor, not by hand.

## Testing

- Automated tests and test scenes go in `tests/` only, and must never change game files. Results and screenshots go in `tests/output/`.
- Run a test scene headless with fixed timing:
  `Godot --headless --path . --fixed-fps 60 res://tests/<test>.tscn`
- `tests/` should be kept out of exported builds (export filter).

## Git

- Repo: `github.com/AlloyFoot/phantomachy`. Work happens on the `additions` branch and is merged into `main` with pull requests.
- Commit messages: short, present tense, saying what changed (e.g. "Add super meter and HUD bar").
