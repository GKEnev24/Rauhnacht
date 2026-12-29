# Development

> This page gives away the story.

## Run and export

Open `game/` in Godot 4.8, or:

    godot --path game
    godot --path game --export-release Windows ../build/Rauhnacht.exe      (not with --headless: the shaders are only prepared with a graphics card)

Create `build/` before exporting. The export templates for 4.8 must be installed.

## How the game is put together

`main.gd` puts the valley, the player, the story and the screens together. A death, a retry or a return to the title rebuilds the scene from the saved state.

| Folder in `game/scripts` | What is there |
|---|---|
| `core/` | `game.gd` (input, settings, saves), `rules.gd` (every number in the fighting: weapons, skills, enemies), `sound.gd` |
| `actors/` | `fighter.gd` with `player.gd` and `foe.gd` on top, `person.gd` (a body, its face and what it holds), `actor.gd` (people in scenes), `fx.gd` |
| `story/` | `director.gd` stages scenes: cameras, dialogue, lip movement, chases, interiors. `story.gd` and `saga.gd` are the plot, one function per mission; the table at the top of `saga.gd` is the order of play |
| `world/` | Terrain, trees, weather, fires, materials. `life.gd` is what nobody asked for: chimney smoke, snow off the boughs, crows, a hare, calls in the night. `paths.gd` finds ways round obstacles near the player. `wilds.gd` runs everything between missions. `town.gd` says who lives where and what they do at each hour; only those near enough to be seen exist |
| `ui/` | On-screen display and menus |
| `dev/` | The automated player and the tests |

A mission is a list of numbered steps. `Game.state.mission` and `Game.state.step` say where the player is, and any step can be started cold, which is how saves work.

The mine, the ice cave and the abbey are far below the valley, at y = -300.

## What the graphics card holds and draws

- **Forest** (`world/forest.gd`): every frame it gathers only the trees near the camera and inside the picture. Far ones are flat cards, and the two forms dissolve into each other. Their snow and the gloom between their boughs are drawn by the shader, because photographed normals blur to nothing at that size. Tree shadows are thrown square by square, so the shadow maps draw only the squares they show.
- **Shared pictures.** What several people wear is stored once: `python tools/share_textures.py` after rebuilding people.
- **Prepared shaders.** The export bakes them (`shader_baker` in `export_presets.cfg`), so it has to run without `--headless`.
- **Occlusion.** Hills, houses, the inn and the manor are occluders, so what stands behind them is not drawn. Distant shadows come from the terrain alone.
- **Streaming.** People and the inside of the house are loaded in the background when the player comes near and given back when he leaves (`Person.expect`, `Person._forget`, `Mats.forget`, `Valley._process`).
- `tests/gauge.tscn -- --sandbox --mission=1 --step=1` prints the milliseconds, triangles and memory of four places; `at=x,z,yaw` (several with `;`, and `room=mine` for an indoor place) measures one place of your choice, `parts` switches one thing off at a time, `textures` lists what is loaded.
- No material may set `SSS_STRENGTH`. Its first use makes the engine compile the second half of every shader in the game: 7.0 GB of memory in a town instead of 3.0, all of it held by the graphics driver, where Godot's own figures do not show it. Skin gets its soft edge from `BACKLIGHT`. `--memory` prints what the engine knows beside the private bytes of the process: in Lindtal on Ultra 5.3 GB are private and 3.3 GB in use, of which the engine has 0.75 and the card 1.8; most of the rest is what the driver keeps for some 1,650 pipelines (it grows for ten seconds after loading and then stands still).
- **Reflection probes:** every furnished house has two, and up to five houses are open at once on Ultra. The engine crashes when there are more than `reflection_count`, so that is 16; `--memory --graphics=3 --at=3400,420,0 --walk=3385,400;3366,353;3330,310;3297,288` walks where it crashed with 8.
- **Pace:** `Game._pace` never lets the card draw more pictures than the screen can show, and 15 a second while another window is in front. Ultra uses 2x edge smoothing beside SMAA and a 4096 shadow map: 4x and 8192 cost 1.3 ms and 190 MB more, and no picture showed it.
- Cut stone (`masonry`, `slab`) has no texture of its own: `blocks` in `surface.gdshaderinc` lays marble in courses. The skulls and bones in the crypt are MultiMeshes placed by `Director._dead`; they throw no shadow and end at 48 m, or they would be drawn through the walls.
- `tests/ram.tscn` shows what each effect costs in memory.
- **Houses one can enter.** `tools/blender/buildings.py` makes the shell, `<kind>_in` (stack, inner boards, ties, dividing wall), `<kind>_steps` and the door leaf. `Rooms` furnishes the nearest two to four of them within 22 m and strips them again at 34 m; the instance uniform `clear` turns the painted glow of their windows into glass. Three furnished houses cost 1.3 ms at 1280 x 720 on an RTX 5060 Ti.
- **Mirror.** `Mirror` draws the country a second time from under the nearest sheet of ice in the picture, at half size on Ultra and a third on High, without small growth and lamp shadows. It is off while no ice is in the picture. 1.4 ms.
- **Growth on the card.** `sow.gdshader` and `stray.gdshader` are particle shaders without any motion of their own: each particle owns one square of the ground round the eye and works out from the number of that square whether something stands in it. Nothing is stored and nothing crosses to the card but the place of the eye. 0.5 ms for 32,400 tufts.
- **Mist** is a `FogVolume` that follows the eye and reads the height of the ground (`mist.gdshader`).
- **Colour grading** is a gradient made from the mood of the sky (`Atmosphere._graded`): dark parts take the colour of the sky, light ones that of sun or moon.
- **Relief.** Field stone, paving and cut stone are stepped through in depth within 11 m (`relief` in `surface.gdshaderinc`), read from the height in the blue of their `_r` picture.
- Screen reflections run only on Ultra and under a roof; soft shadow edges that widen with distance only on Ultra.

Use `terrain.ground()` for where feet stand: it knows the ice of the lake. `terrain.height()` is the bare ground, the lake's bed included.

## How bodies move

- `Person.STRIDE` is the ground each walk really covers, measured by `tests/stride.gd`; `Person.go()` plays it at the speed of the ground, so soles do not slide. `Person.drink()` lifts the flask with the arm alone, so he drinks while he walks.
- Moves in `Person.STEPS` carry the body forward by themselves (root motion). `Fighter.heart()` is where the camera and the lock-on mark aim. `tests/arena.tscn -- feel=mark foes=carver` measures how far the mark is from the hips.
- `Player._walk()` gains and loses speed over a step or two; `_bend()` leans the body into it.

## How enemies decide

- **Attack tokens.** `foe.gd` hands out a turn to attack. It works as the designers of God of War describe theirs: there are always `Rules.TOKENS` tokens, `Rules.price()` says what an attack costs on each difficulty, and `Rules.pause()` how long the gap is. Story and Adventure let one enemy attack at a time, Hard two common ones; shooters pay from the same purse. Those in the picture go first, and nobody strikes from outside it until he has held the turn for 4 s. Whoever is interrupted keeps the turn for 2 s, so that beating one holds the others off. A boss and his helpers wait for each other. Everyone without a token makes a loose ring round the player (`_watch`): they walk round him, share out the space, taunt and back off. `--brawl` measures all of it. Whoever gets the turn cries out and storms in (`_step_in`, `_rush`) while the others step back, and once it has struck it falls back too (`_retire`). Nothing on screen marks it. `tests/arena.tscn -- feel=turns foes=reaver,runner,runner,reaver out=<prefix>` prints who strikes when.
- **Keeping up.** Nobody chases a running player from behind only: they aim at where he will be, run as fast as he does, and one that has dropped far behind out of sight comes out of the trees ahead of him, at most twice (`_approach`, `_overtake`; `feel=run`).
- **Paths.** `Paths` keeps a small grid round the player up to date and runs A* on it. Foes, companions and villagers all walk by it.
- **Bosses** that are pinned, beaten without an answer, or cannot reach the player leap to open ground (`_cornered`, `_spring`). `tests/rooms.tscn` measures the open space in every indoor boss room. `tests/arena.tscn -- foes=krampus pin=closed` walls a boss in and counts its leaps.
- `tests/leak.tscn` shows whether the path map leaks into houses, `tests/lens.tscn` whether the camera can leave a room, `tests/arena.tscn -- foes=runner roll=1` prints two rolls in a row, and `tests/lie.tscn` checks that a fallen character stays down.
- **Warnings.** Before something bursts out of the ground, `Fx.warn` lays a decal of cracking, glowing earth on it (`tests/arena.tscn -- warn=1`).
- **Arrivals.** `Director.foe()` never lets one appear in view: it moves the spot out of sight, or the foe starts behind something and runs in. `Director.actor()` does the same for villagers: they start where the player cannot see them and walk in.
- Difficulty is one table per setting at the top of `rules.gd`.

## What moves by itself

- **Clothes, hair and fur** (`garment.gdshaderinc` with one `wear_*.gdshader` per kind of cloth, `fibre.gdshaderinc`). How loose a piece of cloth is was measured in Blender from its distance to the body and stored in the vertex alpha; `Person._sway` tells the shader which way the body is going, `Person._loose` how freely that garment swings. Snow (`settled`) and blood (`gore`) are per person as well.
- **Bodies.** `Glance` turns the head to `Person.gaze`, `Soles` puts each foot on the ground under it. Villagers with `rounds` run errands while `Actor.calm`.
- **Wind** is one global, `wind_strength`, set by `atmosphere.gd`; trees, cloth, flames and drifting snow all read it.
- **The lens** (`film.gdshader`) sharpens, darkens the corners, adds grain, and lets frost grow at the edges in a blizzard. It is off on Low.
- **The film camera** (`Director._frame`) picks another side when somebody stands in front of the speaker.

## Rebuild the assets

The generated files are committed, so this is only needed after changing a script. Needs Python 3 with numpy, scipy, Pillow and soundfile, and Blender 4.5 with the MPFB2 extension and its asset packs.

    python tools/fetch_assets.py            Poly Haven and ambientCG sources
    python tools/make_materials.py
    python tools/make_land.py               the valley, roads, camps and map
    python tools/make_wide.py               the middle of the country, 10 by 30 km round the valley; cuts the passes into what make_land.py has just written, so run it once after each make_land.py
    python tools/make_sides.py              the west and the east, which make it 30 by 30 km; once, on fresh land from make_wide.py. The old ground keeps its height except where the new passes begin
    python tools/make_towns.py              the four cities, and the streets of every place; after make_sides.py
    python tools/make_steads.py             what stands beside the roads, where the chapters outside the valley are played, and the map; after make_towns.py
    python tools/make_steads.py --stages    only where the chapters are played; the steads keep their numbers, which saves rely on
    python tools/ease_roads.py              takes the roads off steep land and levels their beds; then make_roads.py and clear_roads.py
    python tools/clear_roads.py             sets whatever stands in a road or before a door down beside it, on the map too; last of all, --check only tells
    python tools/draw_map.py                paints the map, the country and the valley; make_steads.py and clear_roads.py run it when something has moved
    python tools/make_falls.py              cuts the gorge of the waterfall into the bank above the lake; once, on fresh land from make_land.py, before draw_map.py
    python tools/make_country.py            the 3424 small things beside and between the roads; after make_steads.py
    python tools/make_towns.py --sides      this and make_steads, make_country and make_herbs with --sides add only what belongs to the west and the east, after the rows there are: saves know things by their number
    python tools/make_forts.py              what stands inside the walls of the forts and ruins; once, after make_towns.py
    python tools/make_clouds.py             the clouds over the unseen part of the map
    python tools/make_herbs.py              where the winter herbs grow; after make_steads.py
    python tools/make_crags.py              turns the steep, even banks beside the valley's roads into rock; after ease_roads.py, may be run again
    python tools/make_roads.py              the lie of the roads, for the ruts in them; after make_wide.py
    python tools/make_face.py               pores, creases, freckles and stubble for every face
    python tools/make_audio.py              music and sound effects
    python tools/make_voices.py ...         every spoken line; see the top of the file
    blender -b -P tools/blender/build_anims.py     the movements; the finishers and the strokes of the axe are written in kills.py
    blender -b -P tools/blender/people.py -- [names]
    blender -b -P tools/blender/props.py -- [only=name,name]
    blender -b -P tools/blender/trees.py -- [keep]      keep: do not photograph the twigs again
    blender -b -P tools/blender/fire.py -- torch        and again with pyre; then:
    python tools/make_fx.py                 cracked ground, the sheet of flames
    python tools/make_icons.py              the icons of the menus and the display
    blender -b -P tools/blender/goods.py -- <folder> [part/parts] [only=name,name]      raw pictures of all items; then:
    python tools/make_goods.py <folder>     ink and brush, into game/assets/goods
    python tools/make_carving.py            frames, parchment, cloth, shields, bars and the pointer of the screens; with a file name, a sheet of all of them
    blender -b -P tools/blender/buildings.py
    blender -b -P tools/blender/weapons.py
    python tools/make_boards.py             the boards and tables of the games for coins
    blender -b -P tools/blender/animals.py  crows, the hare, deer, the fox, the wolf
    blender -b -P tools/blender/steed.py    the mare and the horses of the Wild Hunt: naminoff's body and saddlery on bones measured from it, with mane and tail; -- <folder> look for pictures
    blender -b -P tools/blender/dog.py      the dog: the scanned shepherd straightened, on bones of the horse's names, with hair in layers; -- <folder> look for pictures
    python tools/make_horse.py              the drawings in the ice cave

`people.py` dresses a MakeHuman body; `dress.py` grows the hair, brows and beards strand by strand, drapes shawls, winds scarves and ties aprons, tucks each layer of clothing under the next, and bakes the shade between them into the vertex colours. Materials whose name ends in `_in` are under a roof and get no snow.

A line of dialogue is found by a hash of the speaker and the words. After changing one, run `make_voices.py` again, or it will be silent. Speaking the lines needs a second Python with `qwen-tts`, a graphics card with 8 GB, and about 10 GB of free memory.

## Tests

`--sandbox` keeps a run away from the player's own save and settings, and from the mouse. It also prints `WAITED` whenever the whole game had to stop for something that nobody had asked for in time.

    godot --path game -- --sandbox --bot --mission=0                 plays from there to the end
    godot --path game -- --sandbox --bot --only --fast --mission=5   one mission, scenes shortened; --weak or --weak=0.4: everybody is nearly beaten already, or has that part of his health
    godot --path game -- --sandbox --bot --talk --mission=5          talks to whoever the story waits for, checks that the marker moves on
    godot --path game -- --sandbox --flow                            new game, death, retry, title, continue
    godot --path game -- --sandbox --mission=20 --step=3 --again     skipping scenes, and what is kept when he dies in a wave or a chase
    godot --path game -- --sandbox --mission=6 --abroad --shots=a/   all 51 places, a gallop, a far lake; --few or --place=6,10 for some
    godot --path game -- --sandbox --mission=6 --folk --shots=a/     the people beyond the valley, every task to its reward by both its ways, and a ride; --task=mill for one, --other for the second ways only
    godot --path game -- --sandbox --mission=6 --town --part=day     a city by day: walkers, stalls, greetings, answers, the stowed axe; --part=night: the way home, beds, a night's sleep; --part=bed; --part=home for Kaltental; --part=fort --place=6 for the tents; --place=8 for the other city
    godot --path game -- --sandbox --mission=6 --rest --part=still   sets down and measures every thing of every place and farm: what hangs, what is buried; --part=loose lets things fall, --part=sweep --of=valley|country|sites looks for anything in the air, --part=rooms and --part=shove
    godot --path game -- --sandbox --mission=6 --explore --part=smooth  how evenly the pictures come at a gallop, and what every slow one was busy with (--road=4 --graphics=3; --who names every script that takes more than 6 ms); --part=tired  the horse's wind; --part=trample  riding people down; --part=gaze  pictures along the paths and roads (--paths=5,7 --roads=2 --hour=20)
    godot --path game -- --sandbox --mission=6 --explore --part=trip  the figure on the map; --part=mishap --only=robbers,wheel what stops him, --part=hours passing the time, --part=sides the new places
    godot --path game -- --sandbox --mission=6 --notices             notice boards, a kept picture, the singers, the bed by the stove; --all for every board
    godot --path game -- --sandbox --mission=6 --sheets              the clerk's drawings: found, dug up, in the book; --draw takes the pictures they are made from
    godot --path game -- --sandbox --mission=6 --memory              memory of the whole process and milliseconds of the card at --at=x,z,turn;x,z,turn, on --graphics=0..3, with --off= or, one after the other in the same place, --each=ssao,ssil,fog,msaa,moon,mirror
    godot --path game --write-movie reel.avi --fixed-fps 30 -- --sandbox --mission=6 --explore --part=reel   the short scenes one after another, to be cut by the frames it prints (--only=veil,krampus); --part=scenes  checks them, --part=legs  that he runs instead of gliding, and the cooldowns; --part=kills  every finisher from the side (--game: as it is filmed), --part=deeds  what he does with his hands and how it is filmed (--only=xrose,skin,smoke --nth=1)
    godot --path game -- --sandbox --mission=6 --explore --part=atlas   the painted map from far and near, and the small one
    godot --path game -- --sandbox --mission=6 --nights              the twelve nights in their order, and whether every page of the quest book fits the screen
    godot --path game -- --sandbox --mission=6 --bout                the four rings, a fight won and a fight lost; --at=2 for one ring only
    godot --path game -- --sandbox --mission=6 --sledge              every sledge run ridden once; --at=1 for one, --shots=a/ for pictures at normal speed
    godot --path game -- --sandbox --mission=6 --weather             each kind of weather by day and by night
    godot --path game -- --sandbox --mission=6 --deeds               the house with every trophy in it
    godot --path game -- --sandbox --mission=6 --works               a vein broken, a chest opened, a bell rung, a hand warmed: each with its own movement
    godot --path game -- --sandbox --mission=6 --explore             tasks in every village and how they are found, blank map, marks, the compass in stretches, what the skill tree keeps to itself, one of each small thing; --part=axe, help, map, land or horse (every gait, the leap, the fall)
    godot --path game -- --sandbox --mission=6 --flay                a hind from both sides, a fox and a wolf skinned, a hare taken
    godot --path game -- --sandbox --mission=6 --roast               meat and fish held over a fire by the road: raw, brown and burnt
    godot --path game -- --sandbox --mission=6 --smudge              herbs gathered in eight places, then the house smoked on foot; --home for four places only
    godot --path game -- --sandbox --mission=6 --yule                the fir cut blow by blow, dragged home with the walking keys, set up and hung with all eight things
    godot --path game -- --sandbox --mission=8 --wanted              the six who are wanted: beaten, heard, handed over or let go; --at=5 for one
    godot --path game -- --sandbox --mission=6 --town --part=roofs   nobody's way leads through a house and nobody walks on one; --stops=1,8 for some places only
    godot --path game -- --sandbox --mission=6 --town --part=stand   everybody in every place at three hours of the day: feet on the ground, nobody in a wall or in somebody else, and every door above the snow
    godot --path game -- --sandbox --mission=6 --explore --part=ways,crash,call,ride   down every road with the real walls; at a gallop into houses, and where the horse goes then; the horse called round a house; along the roads at a gallop (--near=1,3 or --far=0)
    godot --path game -- --sandbox --mission=6 --explore --part=ghosts,herds   whether anybody who walks, or any animal in flight, is ever inside something solid; --place=1 for one place
    godot --path game -- --sandbox --mission=6 --kennel --poses --coats   the dog's body by itself in every pose, gait and coat; needs --shots=a/
    godot --path game -- --sandbox --mission=6 --veil              the waterfall from ten places, waded through, what lies behind it, and what it costs the graphics card; --night, --still, --film
    godot --path game -- --sandbox --mission=6 --dog                 the dog: found, fed, at heel, leading, warning, out of a fight, at home
    godot --path game -- --sandbox --mission=6 --town --part=tour --shots=a/  roadside places and villages, one picture after the other; --at= --kind= --far= --stops=
    godot --path game -- --sandbox --mission=6 --explore --part=people,drive,house,enter   conversations and marks, the wagon (--stops=all), the house, how enemies come
    godot --path game -- --sandbox --mission=6 --ways                camps, wagons, trails, wolves, waters, contests, rides, travellers; --part=wolf,ride for some
    godot --path game -- --sandbox --mission=6 --pen                  those who fight from afar stay inside the ground of a fight
    godot --path game -- --sandbox --mission=6 --steps                how far the planted feet slide in every gait, and how soon he stands
    godot --path game -- --sandbox --mission=6 --town --part=sit      whoever sits, from the side; needs --shots=a/
    godot --path game -- --sandbox --mission=6 --indoors            the floor of every house over the ground, through doors and up the stairs of each kind, people at home, what it costs; --part=ground,walk,people,far,shelter,blows,seep,save, --place=14, --kind=farm, --hour=12
    godot --path game -- --sandbox --mission=6 --sheen              ice, woods and walls by morning, noon and night, and what mirror, grass, lights and mist cost; --part=ice,woods,walls,cost; --part=tour [--level=0..3] [--place=1,3] [--hours=12,20] shows what he sees in many places
    godot --path game -- --sandbox --mission=6 --seats               measures what is under everyone who sits, in every place, in rooms and in scenes; --part=towns, rooms, story or poses, --every for a picture of each
    godot --path game -- --sandbox --mission=6 --chase --looks=wolf  one kind of animal, whole and its head from three sides; needs --shots=a/
    godot --path game -- --sandbox --mission=6 --wild                shrines, camps, hunts, names, silver
    godot --path game -- --sandbox --mission=6 --ui=shots/a          every screen, with a check for overlapping text

`tests/clip.tscn` lists buildings, props and trees that stand in one another. `tests/edge.tscn` (`-- --mission=6`) runs out of the valley on every side and must be stopped by its walls. `tests/alive.tscn` and `tests/effects.tscn` take pictures of what moves (`-- out=prefix`). `--bot --still` stands in one place and prints what the villagers and animals do.

`tests/` has viewers for one fight, one character, one weapon in the hand (`grip.tscn`) or one place.
