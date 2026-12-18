# WARD 13

A first-person, found-footage survival horror game built with **Godot 4.3** (GDScript).
You are a journalist locked inside the abandoned Merrow Institute with nothing but a
camcorder: night vision, a dying battery, and whatever you can run, climb or hide behind.
There are no weapons. You can only run, hide, close doors — and keep recording.

## Features

- **Camcorder core loop** — toggle night vision (F), battery drains while active,
  pick up batteries, REC overlay with timestamp, VHS grain / scanline post shader,
  lens flicker. Night vision makes you visible to the enemy from much farther away.
- **Two enemy types**
  - *Stalker* — patrols with NavigationAgent3D, hears sprinting and doors,
    sees you if you are lit (night vision counts), loses you when you hide,
    searches your last known position and physically checks hiding spots.
  - *Chaser* — scripted hunter for the escape sequence; always knows where you are.
- **Hiding spots** — lockers and under-bed spots. Enemies can open them and drag you out.
- **4 connected areas** — Entrance Hall → Ward 13 → Basement → Courtyard, with a
  clear beginning, middle and ending.
- **Objectives** — find the ward key, collect the fuse, restore power, escape through
  the gate. 5 collectible notes tell the story.
- **5 cutscenes** — intro (arrival), first enemy reveal, mid-game scare, ending win,
  plus a death variant. All built with AnimationPlayer camera tracks + audio tracks +
  caption Labels, skippable by holding E. The REC HUD stays on during cutscenes.
- **Checkpoints / autosave** on every area transition, pause menu, settings
  (volume, mouse sensitivity, fullscreen), death screen with retry-from-checkpoint,
  credits.
- **Audio** — ambient loops, positional 3D footsteps, heartbeat/breathing by enemy
  proximity, chase music layering, all on dedicated audio buses (Master/Music/
  Ambience/SFX/Enemy/Player).
- **Gamepad support** (left stick move, right stick look, full action mapping) and
  keyboard: WASD, Shift sprint, Ctrl crouch, Q/R lean, E interact, F night vision,
  Esc pause.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Look | Mouse | Right stick |
| Sprint | Shift | LT |
| Crouch | Ctrl | B |
| Interact / leave hiding / hold to skip cutscene | E | A |
| Night vision | F | Y |
| Lean | Q / R | LB / RB |
| Pause | Esc | Start |
| Debug screenshot | F9 | — |

## Running

1. Install [Godot 4.3](https://godotengine.org/download) (standard build, no .NET needed).
2. Open the project folder in Godot, or run from a terminal:

```sh
godot --path . res://scenes/ui/main_menu.tscn
```

3. Export (optional): install export templates via the editor, then use the included
   `export_presets.cfg` presets for **Windows Desktop** and **Android**.

## Telegram live progress (optional, dev feature)

The `TelegramReporter` autoload posts screenshots and status messages to a Telegram
bot during gameplay: on game start, every 60 seconds, on new areas, on cutscene
start, on first enemy sight, on death and on the ending. F9 sends a manual screenshot.

Configuration lives in `config/telegram.cfg` (gitignored — create your own):

```ini
[telegram]
bot_token = "YOUR_BOT_TOKEN"
chat_id = "YOUR_CHAT_ID"
enabled = true
```

Uploads are queued and rate-limited (1 per 10 s) and never block gameplay; failures
only log a warning.

## Project layout

```
scenes/       ui, player, enemies, props, cutscenes, levels (.tscn)
scripts/      logic only - zero asset paths, zero load()/preload()
assets/       CC0 assets grouped by type and source (models, textures, hdri, audio, shaders)
config/       telegram.cfg (gitignored)
```

Every asset (meshes, textures, audio, shader, animations) is wired through
`.tscn` / `.tres` scene resources and `@export` assignments — never loaded from code.

## 100% CC0 assets

All assets are CC0 / public domain (Poly Haven models, textures and HDRI;
OpenGameArt CC0 audio packs). Full list with source URLs and license proof:
[CREDITS_ASSETS.md](CREDITS_ASSETS.md). No attribution is required; credited anyway.

## Technical notes

- Forward+ renderer on desktop (volumetric fog, SSAO, glow), Mobile on Android.
  For software-rendering diagnostics you can launch with
  `--rendering-method gl_compatibility` (VHS shader works, fog/SSAO do not apply).
- Navmesh is baked at level load from static collision (`NavigationRegion3D`),
  door leaves are excluded from the navmesh source so enemies path through doorways
  and open them by proximity.
- Saves: `user://save_01.json` (single checkpoint slot), settings: `user://settings.cfg`.
- Occluders, limited dynamic lights and low-poly CC0 furniture keep the frame rate
  stable on mid-range hardware.
