# A Light for Hollowpine

A 3D Christmas story game for Windows. Around half an hour, with two endings.

![Title screen](docs/images/title.jpg)

Three winters ago a silence came down on the valley of Hollowpine, and its twelve lamps went out one by one. On Christmas Eve old Anselm, the lamplighter, climbs the mountain to light the last one and doesn't come home. His granddaughter Wren takes his lantern and goes after him.

## Play

Download **ALightForHollowpine.exe** from the [latest release](https://github.com/GKEnev24/a-light-for-hollowpine/releases/latest) and run it. There is nothing to install.

The file isn't code-signed, so Windows SmartScreen may warn about it. Choose *More info*, then *Run anyway*.

Needs 64-bit Windows 10 or 11 and a graphics card with Vulkan support. If it runs slowly, lower the quality in Settings.

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move / look | WASD / mouse | Left / right stick |
| Run | Shift | LB or LT |
| Use, talk, continue | E | A |
| Flare the lantern | F or right mouse button | X |
| Pause | Esc | Start |

The game saves by itself. Keep the flame alive: cold and wisps wear it down, and lit lamps refill it. Ten paper stars are hidden along the way.

| | |
|---|---|
| ![The village](docs/images/village.jpg) | ![Juniper the reindeer](docs/images/juniper.jpg) |
| ![Crossing the ice](docs/images/lake.jpg) | ![The climb](docs/images/climb.jpg) |

## How it was made

Everything in the game was made for it, by code in this repository: models, textures, animation, music, sounds, story and world. No asset packs. The game itself runs on [Godot 4.8](https://godotengine.org).

| Folder | What is there |
|---|---|
| `game/` | The Godot project: scripts, shaders, generated assets, tests |
| `tools/blender/` | Python scripts that model, rig and animate everything in Blender |
| `tools/make_textures.py` | The 14 surface textures |
| `tools/make_audio.py` | Composes and synthesises the music and sound effects |
| `tools/build_world.py` | Shapes the valley and checks that the story can be walked |
| `docs/` | [How the pieces fit together](docs/DEVELOPMENT.md) |

Third-party software notices are in [THIRD_PARTY.md](THIRD_PARTY.md). Built with help from Claude.
