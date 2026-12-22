# Development

> This page gives away the story.

## Run and export

Open `game/` in Godot 4.8, or:

    godot --path game
    godot --path game --headless --export-release Windows ../build/ALightForHollowpine.exe

Create `build/` before exporting. The export templates for 4.8 must be installed.

## Rebuild the assets

The generated files are committed, so this is only needed after changing a script. Needs Python 3 with numpy, scipy and Pillow, and Blender 4.5.

    python tools/make_textures.py
    python tools/build_world.py
    python tools/make_audio.py
    python tools/make_icon.py
    blender -b --factory-startup -P tools/blender/encode_audio.py
    blender -b --factory-startup -P tools/blender/build_nature.py
    blender -b --factory-startup -P tools/blender/build_village.py
    blender -b --factory-startup -P tools/blender/build_props.py
    blender -b --factory-startup -P tools/blender/build_characters.py

Material names in the models (`knit_2f6157`: surface and colour) are turned into shared Godot materials by `scripts/core/assets.gd`. Objects ending in `-colonly` or `-convcolonly` become colliders, and empties mark places such as flames and doors.

## How the game is put together

- `main.gd` builds the valley behind a loading bar and hands over to the menu and the story.
- `story/story.gd` runs the plot. `Game.state.step` says where the player is, and `restore()` can rebuild the world for any step, which is how saves work. All the words are in `story/story.json`.
- `world/` holds the terrain, weather, lamps and fires. `actors/` holds Wren, the villagers, the wisps and the Hush. `ui/` holds the menu and on-screen text.

## Story

| Chapter | What happens |
|---|---|
| Twelve Lamps | Wren finds Anselm's letter, takes the lantern and lights the village |
| Tune and Hammer | Three bells bring back Juniper the reindeer; a music box waits across thin ice |
| The Carol | The tune is played on the chapel bells and the storm on the pass lets go |
| The Climb | From fire to fire through the blizzard, reading Anselm's pages |
| The Twelfth Lamp | At the top stands the Hush: the silence left when nobody would say Grandmother Elin's name |
| The Empty Chair | Christmas dinner, which differs with what Wren chose |

## Tests

A bot plays the whole game through real input, physics and dialogue. It exits with 0 when it reaches the credits.

    godot --path game res://tests/playthrough.tscn -- --sandbox speed=8 stars
    godot --path game res://tests/playthrough.tscn -- --sandbox speed=4 from=8 ending=banish

`--sandbox` keeps it away from your own save. `tests/save.tscn` covers saving, damaged saves, continuing and pausing; it needs `APPDATA` set to a folder whose name contains `throwaway`. `tests/look.tscn` renders chosen viewpoints.
