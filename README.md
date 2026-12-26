# Spirit of a River (Godot)

A relaxing, contemplative game inspired by Terra Nil. You are the spirit of a spring in a dry little valley. You lead your stream to sleeping places, wait while they come alive, and grow new branches until the whole valley breathes again, city by city, across Iraq.

It's made with **Godot 4.7** (GDScript, Compatibility renderer), and built for modest hardware: Intel Macs, old laptops and integrated GPUs.

**The look is low poly**, in a style called *Lapis facets*: cut-stone shapes in turquoise, lapis blue and gold, on floating islands seen by a fixed camera.

## Play

The game shows no text while you play: only the ending line, "The valley breathes again." (Mosul: "The Tigris flows again.")

| Action | Control |
|---|---|
| Lead a stream | Left-drag from the water (spring, a stream, or an awakened place). A soft glowing white line along the banks shows where a new branch can start |
| Undo the current stream (or the last held puzzle stele) | ↶ button (top-left), or `Z` / `Backspace` |
| Travel between stages | Rest the cursor on a three-waves sign |
| Pause | `Space` |
| Fullscreen | `F` or `F11` (starts fullscreen) |
| Show the frame rate | `F3` |
| Leave a valley | ⌂ button (top-right), or `Esc` |
| Leave the map | Menu button, or `Esc` |
| After the ending | Click to return to the country map |

**Rules**
- You start with **one branch** (the drop icon, top-left). Drag a stream into a place and it locks to it; the ring fills on its own (8–12 s).
- Once a place is alive, life blooms around it, its animals arrive, and you gain **one new branch**.
- Streams can't run alongside each other. Boulders and trees that grew back block the way (a puff of dust and a soft tock tell you so). A free corridor to every sleeping place is always kept.
- **Undo** only affects the stream you're drawing, or the last stele held in an unsolved puzzle.
- When every place on a stage is alive, pale grass covers the rest of its ground.

## Journey

You revitalize **Iraq, 14 cities**, from Nasiriyah to Mosul:
1. four levels in a line: **Nasiriyah → Samawah → Diwaniyah → Najaf** (1, 2, 3, then 4 stages);
2. three branches, **Karbala**, **Hillah** and **Kut**, all needed to open **Baghdad**;
3. **Samarra → Kirkuk** and **Baqubah → Sulaymaniyah**, both needed to open **Erbil**;
4. **Erbil → Mosul**, where the journey ends by **joining the Tigris**.

On the map: **white** = not yet available, **glowing blue** = available, **green leaf** = revitalized. Hover over a point to see its name; click a blue one to go there. Replaying a revitalized city doesn't change your progress. When all 14 are alive: "The land breathes again."

**Regions.** All share one palette; the dry ground and the plants change. Marshes (Nasiriyah: dark mud, reeds, date palms, the reed marsh), river plains (warm sand, the meadow), western desert (Samawah, Najaf, Karbala: pale dunes, palms and bushes, the stone basin) and northern mountains (Kirkuk, Sulaymaniyah, Erbil, Mosul: grey stone, pines, the grove).

**Stages.**
- **Two stages (Samawah):** a waterfall on the right edge leads down to a lower stage fed by a plunge pool. Reaching the waterfall costs your branch, refunded when you land. Branch points travel with you.
- **Three stages (Diwaniyah):** upper stage → the **water temple** (a ziggurat in the centre; it charges for 30 s, then awakens its stage in four steps and gives back two branches) → a **puzzle** of steles **I**, **II**, joined in order (white ring = its turn, red = locked, gold = held). Solving it awakens the **shrine**.
- **Four stages (Najaf and after):** a main stage with two waterfalls; right → temple → point **I**; left → one place, points **II** and **III**, and the shrine. The puzzle spans the valley.
- **Mosul:** the dry Tigris bed lies along the main stage's back edge; it takes a stream once everything else is alive.

**Story scenes.** Karbala, Hillah and Kut have characters on their main stage. Their scene starts the first time a stream reaches a place there; lines appear in speech bubbles (no names are shown), and some characters walk off the island. Dialogues live in `scripts/story.gd`.

**Wildlife.** Pond: frogs, fish, ducks. Grove: birds, a bear. Meadow: butterflies, deer, rabbits. Old tree: pink butterflies, a fox. Stone basin: fish, dragonflies. Reed marsh: water buffalo, pelicans, kingfishers. Temple: herons, birds, butterflies, dragonflies. Shrine: deer, a wolf pack, birds, butterflies.

## Menu and saves

- **New game:** choose one of 3 journeys (overwriting a used one asks first). **Continue:** each slot shows how many cities are revitalized. **Options:** sound volume.
- **Autosave** happens the moment the ending line appears. Leaving a valley early doesn't save it.
- Saves (`save.cfg`):
  - macOS: `~/Library/Application Support/spirit-of-a-river/`
  - Windows: `%APPDATA%\spirit-of-a-river\`
  - Linux: `~/.local/share/spirit-of-a-river/`
- Saves from the Rust version (`save.txt`) aren't read by this version.

## Ready-made builds

| Platform | File | How to run |
|---|---|---|
| Windows 10/11 (64-bit) | `SpiritOfARiver-windows.zip` | Unzip, double-click `SpiritOfARiver.exe`. If SmartScreen warns: *More info → Run anyway* |
| macOS 10.13+ (Intel and Apple Silicon) | `SpiritOfARiver-macos.zip` | Unzip, then **right-click → Open** the first time (the app is ad-hoc signed, not notarized). If macOS still refuses: `xattr -cr "Spirit of a River.app"` |
| Linux x86_64 | `SpiritOfARiver-linux.tar.gz` | `tar xzf …`, then `./SpiritOfARiver.x86_64` (needs OpenGL 3.3 and X11 or XWayland) |

Each is a single self-contained file (the game data is embedded).

## Open, run and export

1. Install **Godot 4.7** (standard build, not .NET): https://godotengine.org/download
2. *Import* → pick `project.godot` → *Run* (F5).
3. To export: *Editor → Manage Export Templates → Download*, then *Project → Export*. Presets for Windows, macOS and Linux are ready (`export_presets.cfg`), writing to `build/`.

From a terminal:

```sh
godot --headless --path . --export-release "Windows" build/windows/SpiritOfARiver.exe
godot --headless --path . --export-release "macOS"   build/macos/SpiritOfARiver.zip
godot --headless --path . --export-release "Linux"   build/linux/SpiritOfARiver.x86_64
```

## Tests

```sh
godot --headless --path . res://tests/test.tscn
```

They check the city graph and merges, story placement and line order, that every valley is generated with all places reachable, and they **auto-play** Nasiriyah, Diwaniyah, Najaf and Mosul to the end (a small bot in `tests/autoplay.gd` finds stream paths). They also check that the 3D view lines up with the 2D grid, follows whole games, and can show every stage of every city. About a minute.

Screenshots (needs a display, or `xvfb-run`):

```sh
godot --path . res://tests/shot.tscn -- <city|menu|map> <seconds of auto-play> out.png [stage]
```

## Low-poly art

Every 3D object is **built in code** in `scripts/lowpoly/props.gd` from a few flat-shaded parts, with its colours at the top of the file. To replace one with your own model:
1. Model it in Blender (or any 3D tool): 1 unit = 1 cell, standing on the ground, animals facing +X, colours painted on the vertices.
2. In Godot, save its mesh as `assets/models/<Name>.res` (`Tree.res`, `Palm.res`, `Deer.res`…). It takes over from the built one.

The regions' dry colours are in `Stage3D.PALETTES`. Story characters are `Cesar`, `Soldier`, `Altair`, `Samira`, `Adam` and `Cain` (names never appear in the game).

The HUD icons, waves signs and numerals are drawn as vectors in `scripts/icons.gd`. The country map is built in `scripts/country_map.gd`.

## Sound

The music and sounds are synthesized (seed 7) and saved as WAVs in `assets/audio/`, so they load instantly. Four looping layers (pad, melody, wind, water) follow how alive the valley is; one-shot sounds play for drips, connections, awakenings, undo, blocked strokes, travel and the ending. Water bubbles come in short bursts (1–3, every few seconds). Replace any WAV with your own of the same name.

## Code layout

| File | Role |
|---|---|
| `scripts/main.gd` + `scenes/main.tscn` | App: menus over a living valley, save slots, options, country map, valleys; the stage viewport and lighting |
| `scripts/valley.gd` | One valley: stages, travel through waterfalls, input, undo rules, puzzle sync, story bubbles, HUD, ending |
| `scripts/world.gd` | Generation: 24×24 stages, spring or plunge pool, boulders, places, temple, steles, shrine, layouts per city |
| `scripts/river.gd` | Branches and points, drawing rules, locking, puzzle holding/solving, undo |
| `scripts/life.gd` | Places filling and awakening, life spreading, corridors kept clear |
| `scripts/fauna.gd` | Animals, fish, birds, insects, particles, fountains |
| `scripts/story.gd` | Story scenes: cast, placement, line timing, characters leaving |
| `scripts/country.gd` | Cities, links, regions, border and rivers |
| `scripts/country_map.gd` | The faceted map and its markers |
| `scripts/lowpoly/stage3d.gd` | The 3D view of a stage: island, streams, plants, animals, and the rings and marks over it. Reads the game's state, never changes it |
| `scripts/lowpoly/props.gd`, `mesh_kit.gd` | The low-poly models, and the tool that builds them |
| `scripts/icons.gd` | Vector icons, waves signs, roman numerals |
| `scripts/gfx.gd` | Isometric projection, a few shapes, text, day tint |
| `scripts/audio.gd` | Autoload `Sfx`: music layers and sound effects |
| `scripts/save.gd` | Autoload `Saves`: 3 slots and volume |
| `scripts/ctl.gd`, `scripts/layer.gd`, `scripts/rng.gd` | Input state, delegated drawing layers, deterministic noise |
| `shaders/land.gdshader`, `water.gdshader`, `fall.gdshader`, `prop.gdshader` | The ground (carved by a shore map), lapis water, falling water, and objects that grow, sway and fade |
| `shaders/lapis.gdshaderinc` | What they share: the shore map, carving, sky light |

**How a stage is drawn.** A fixed orthographic camera at 30° matches the 2D isometric projection exactly, so input, rings and signs work the same. The island is one static mesh; streams are drawn into a small *shore map* that lowers the ground and places the water. Plants are `MultiMesh`es that grow on the GPU. The 3D picture is never taller than 1080 lines (`MAX_LINES` in `main.gd`), then scaled to the screen.

## Tuning knobs

| What | Where |
|---|---|
| Fill time / bloom radius per place | `World.fill_time`, `World.bloom_radius` |
| Growth speed | `Life.GROW_RATE` |
| Spacing between places, boulders | `World._try_generate` |
| Cities and links | `Country.CITIES` |
| Dialogues | `Story.KARBALA`, `HILLAH`, `KUT` |
| Projection | `Gfx.ISO_K`, `ISO_TOP`, `ISO_DEPTH` |

## Versions

- **v2.2 (now):** the whole game in low poly (*Lapis facets*): all 14 cities, waterfalls, temple, steles, shrine, Tigris, story characters, country map, icons. The pixel art and its renderer are gone.
- **v2.1:** Nasiriyah and the menu in low poly; `F3` for the frame rate.
- **v2.0:** moved to Godot 4.7 (GDScript): one PNG per sprite, ground computed on the GPU, ready-made Windows, macOS (universal) and Linux builds, headless tests with an auto-playing bot.
- **v1.8 and before:** the Rust/macroquad version (see its README).
