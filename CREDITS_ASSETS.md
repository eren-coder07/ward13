# CREDITS_ASSETS.md — WARD 13

Every asset in this project is **CC0 / Public Domain** (no attribution required),
except the UI font **VT323**, which is **SIL Open Font License 1.1** — a
permissive license that is free for commercial use, allows embedding and needs
no attribution (license text included in the repo).
No CC-BY, no attribution-required licenses are used anywhere.
All files live in `res://assets/` and are wired exclusively through `.tscn` / `.tres`
scene resources — never loaded from code.

## 3D Models — Poly Haven (CC0)

Source pages (each page states "CC0" license):
https://polyhaven.com/a/<id>

| Asset | Used as |
|---|---|
| GothicBed_01 | Ward bed |
| vintage_day_bed | Ward bed (variant) |
| ArmChair_01 | Lobby chair |
| Sofa_01 | Lobby sofa |
| SchoolChair_01 | Ward/common chair |
| SchoolDesk_01 | Ward desk |
| ClassicNightstand_01 | Bedside table |
| GothicCabinet_01 | Storage cabinet |
| GothicCommode_01 | Dresser |
| metal_office_desk | Reception desk |
| WoodenTable_02 | Common table |
| WoodenChair_01 | Common chair |
| Rockingchair_01 | Lobby rocking chair |
| Television_01 | Lobby TV prop |
| WetFloorSign_01 | Ward sign |
| BarberShopChair_01 | Basement chair |

Files: `assets/models/ph/<id>/<id>_1k.gltf` + `textures/` maps.

## Textures — Poly Haven (CC0)

Source pages: https://polyhaven.com/a/<id> (CC0)

grey_plaster_02, damaged_plaster, decrepit_wallpaper, concrete_block_wall_02,
dirty_concrete, old_wood_floor, dirty_tiles, brushed_concrete, rusty_metal_02,
asphalt_02, dirt_floor, ceiling_interior, terrazzo_tiles

Files: `assets/textures/ph/<id>_{Diffuse,nor_gl,Rough}_1k.jpg`

## HDRI — Poly Haven (CC0)

- moonless_golf — https://polyhaven.com/a/moonless_golf — `assets/hdri/ph/moonless_golf_tonemapped.jpg`

## Audio — OpenGameArt (CC0)

All confirmed CC0 on their pages. WAV/FLAC/MP3 originals were transcoded to OGG
(format conversion only, no content change). Temp pack folders are stripped from
the repo; the packed originals remain available at the URLs below.

| Pack | Source page | Files used |
|---|---|---|
| 100 CC0 SFX v2 | https://opengameart.org/content/100-cc0-sfx | doors, wood/wet footsteps, glass, hits, items, misc |
| Different Steps (kdd) | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | stone/wood/gravel/mud/leaves steps |
| 100 CC0 wood & metal SFX | https://opengameart.org/content/100-cc0-metal-and-wood-sfx | creaks, closes, lock open, keys, metal, growls |
| Ambient Horror | https://opengameart.org/content/ambient-horror | ambient_horror.ogg |
| Dark Ambiences | https://opengameart.org/content/dark-ambiences | dark_ambience_1/3/4.ogg |
| Heartbeat Sounds | https://opengameart.org/content/heartbeat-sounds | heartbeat_slow/fast.ogg |
| Static (ScatterNoise) | https://opengameart.org/content/static | vhs_noise_loop.ogg |
| Frequency Static SFX | https://opengameart.org/content/frequency-static-sound-effects | static_burst_1..3.ogg |
| Space Winds | https://opengameart.org/content/space-winds | wind_low.ogg |
| Storm Arwen 2022 | https://opengameart.org/content/storm-arwen-2022 | storm_wind.ogg |
| Reversing Time | https://opengameart.org/content/reversing-time-stuck-in-time | tension_loop.ogg |
| Breathing Tired | https://opengameart.org/content/breathing-tired | breathing.ogg |
| Ghost Breath | https://opengameart.org/content/ghost-breath | ghost_breath.ogg |

## Fonts

| Font | License | Source | Used for |
|---|---|---|---|
| VT323 (Regular) | SIL Open Font License 1.1 (free for commercial use, embedding allowed, no attribution required; license text shipped alongside in `assets/fonts/vt323/OFL.txt`) | https://github.com/google/fonts/tree/main/ofl/vt323 (Peter Hull / The VT323 Project Authors) | Project-wide UI font — menus, HUD, subtitles, touch buttons. Chosen for its VT-terminal / camcorder OSD look that matches the found-footage theme. |

Wired through the project setting `gui/theme/custom_font` in `project.godot`
(applies to every Control node in the game) — never loaded from code.

## Project icon

`icon.svg` — designed for WARD 13, dedicated to the public domain (CC0).
