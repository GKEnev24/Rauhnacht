# Rauhnacht

A dark, story-driven action game for Windows, set on Christmas Eve 1648. Twenty-four story missions, seventeen boss fights, an open valley and two endings. The main story takes roughly 3 to 4 hours.

![Title screen](docs/images/title.jpg)

The Thirty Years War is over. Matthias Rauch has come home to the alpine valley of Kaltental with an axe, a bad leg and holes in his memory. On the longest night of the year, something with horns takes his daughter from her bed. He goes up the mountain to get her back. Almost nothing he is told about that night is true.

## Play

Download **Rauhnacht.exe** from the [latest release](https://github.com/GKEnev24/Rauhnacht/releases/latest) and run it. There is nothing to install.

The file isn't code-signed, so Windows SmartScreen may warn about it. Choose *More info*, then *Run anyway*.

Needs 64-bit Windows 10 or 11, 8 GB of memory (16 is better) and a graphics card with Vulkan support. If it runs slowly, lower the graphics level in Settings. Contains blood, violence and children in danger.

| | |
|---|---|
| ![Krampus](docs/images/krampus.jpg) | ![Frau Perchta](docs/images/perchta.jpg) |
| ![A boss fight](docs/images/fight.jpg) | ![Captain Reiss](docs/images/reiss.jpg) |
| ![The Two Sextons](docs/images/sextons.jpg) | ![Magdeburg burning](docs/images/magdeburg.jpg) |

## Fighting

Pick Story, Adventure or Hard; Adventure is a normal action-adventure, and you can change it at any time. Enemies in a group take turns: while one attacks, the others spread out round you, taunt and wait for an opening, and you hear the next one come.

- **One axe, five steps.** Silver ore from the valley reforges it. Each step looks different and adds a new trick.
- **Parry** just before a blow lands and strike back at once. **Dodge** through what can't be parried. Hold the same key to guard behind the axe.
- **Eight techniques** beyond the plain chain: hook a shield aside, shove, throw the axe, sweep a full circle, leap in from a run and more. Each is shown in the first fight that calls for it, and all are listed under Pause, Fighting.
- **Enemies learn.** Strike the same quick blows over and over, and the better ones catch them and answer.
- Every enemy has a guard as well as health. Break it, then execute them.
- **Four abilities**, won from the story, are paid for with the wrath you build by fighting well.
- **63 skills** on three trees: for the fight, for the road, and for fishing, hunting and dice.
- You heal by killing and by catching your breath between fights. People you know may fight beside you.

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move / look | WASD / mouse | Left / right stick |
| Sprint | Shift | L3 |
| Light attack, execute | Left button | RB |
| Heavy attack, hold to charge | Right button | RT |
| Dodge | Space | B |
| Parry, hold to guard | Q | LB |
| Lock on | Tab | R3 |
| Drink a flask | R | X |
| Stow or draw the axe | X | Y |
| Mark a place, on the map | Right button | Y |
| Whistle for your horse, outdoors (dealers sell them) | hold E | hold A |
| On horseback: gallop, leap, get off | hold Shift, Space, E | hold L3, B, A |
| Answer in a conversation | click, or 1 to 9 | D-pad and A |
| Answer a call in the street | hold the right button, then 1, 2 or 3 | hold RT, then the D-pad |
| Use, talk, rest | E | A |
| Abilities | 1 to 4 | D-pad |
| Map / skills / quests / inventory | M / K / J / I | Back, then LB and RB |
| Pass the time | T | in the pause menu |
| Hurry on, while travelling over the map | E | A |
| Take a picture | P | in the pause menu |
| Pause | Esc | Start |

Every key and mouse button except Esc can be changed under Settings, Change the keys.

## The country

After the first mission you can leave the road. The story itself leads out of the valley and across a country of 30 by 30 km, with four walled cities, forty-seven smaller places and more than eight hundred farms, towers, chapels and ruins beside the roads. Day turns to night. Everyone in the cities and villages has a house, a trade and a bed; they greet you, ask for help and go home when it gets late. There are shops, dice, fishing, hunting, contests, fist fights behind the inns, sledge runs down four mountain roads, wolves, a horse and a dog. Boards by the fires offer paid work and name six people with a price on their heads, and it is you who decides what becomes of them, and in the evening people sing there. Each of the twelve nights between Christmas and Epiphany has a rule of its own. Some days bring snow, some a mist in which no animal sees far, and after a hard frost there are lights in the northern sky. What you have won or hunted hangs on the walls of your own house, and in the corner by the stove there is room for a tree: a fir from the wood behind it, and eight things to hang on it from eight different shops.

Speak with people and ask them about themselves, their trade or the war. More than thirty tasks begin that way, some with a second way through, and the book follows whichever you choose. The map is drawn as you walk and takes marks of your own; clouds lie over what you have not seen. A driver with a covered wagon waits in every village and takes you to another for a few coins. Horses are not given away: dealers at the edge of Kaltental and of five other places sell eight of them, from an old dun for 70 coins to a black one for 650, each with her own coat, speed and wind. A smuggler outside the last houses sells forbidden leaf after dark; with a clay pipe he can smoke it, and most of the herbs that grow in the snow too, and each does something else. Your own house can be given a better bed, a larder, a workbench, a herb shelf and a wood yard, which work on while you are away.

In the valley there are eight bell shrines to rest at and travel between from the map, eight camps, four named beasts from the innkeeper's board, silver to break out of the rock, and the last belongings of twelve lost children.

![The map](docs/images/map.jpg)

## How it was made

The story, world, characters, combat, music, sounds and code were made for this game. The characters are assembled from MakeHuman parts, and many props and surfaces are free scans from Poly Haven and ambientCG. Every source and author is listed in [THIRD_PARTY.md](THIRD_PARTY.md). The voices are spoken by a speech model, a different one for each character.

It runs on [Godot 4.8](https://godotengine.org). [How the pieces fit together](docs/DEVELOPMENT.md) and the [design](docs/DESIGN.md) both give the story away.

Version 1 of this repository was a different game, *A Light for Hollowpine*. It is still in the history and under [release 1.0.0](https://github.com/GKEnev24/Rauhnacht/releases/tag/v1.0.0).

Built with help from Claude.
