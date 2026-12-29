class_name Rules
## The numbers: attacks, enemies, skills, abilities and the axe.

# Attack fields: anim, reach (m), arc (degrees), dmg, post (posture damage), wind (speed before the blow: lower is a longer warning), rec (seconds after it),
# lunge (m), hard (cannot be parried), knock (throws the target down), ring (hits all round, at the ring radius), next (follow-up), hits (extra hit times).
const LIGHTS := [
	{"chain": 1, "anim": "light_1", "reach": 2.1, "arc": 120, "dmg": 1.0, "post": 9, "wind": 0.85, "rec": 0.28, "lunge": 1.0},
	{"chain": 2, "anim": "light_2", "reach": 2.1, "arc": 130, "dmg": 1.05, "post": 9, "wind": 0.9, "rec": 0.30, "lunge": 0.9},
	{"chain": 3, "anim": "light_3", "reach": 2.2, "arc": 120, "dmg": 1.25, "post": 12, "wind": 1.7, "rec": 0.34, "lunge": 1.1},
	{"chain": 4, "anim": "light_4", "reach": 2.4, "arc": 170, "dmg": 1.6, "post": 18, "wind": 0.8, "rec": 0.45, "lunge": 1.2},
]
const HEAVY := {"anim": "heavy", "reach": 2.4, "arc": 110, "dmg": 2.3, "post": 30, "wind": 0.75, "rec": 0.5, "lunge": 1.3, "heavy": true}
const DASH := {"anim": "dash_attack", "reach": 2.5, "arc": 120, "dmg": 1.7, "post": 22, "wind": 1.1, "rec": 0.45, "lunge": 2.6, "heavy": true}
const RIPOSTE := {"anim": "riposte", "reach": 2.6, "arc": 120, "dmg": 3.4, "post": 34, "wind": 1.0, "rec": 0.4, "lunge": 1.0, "heavy": true}
## From the saddle: a quick cut on the side where somebody is, and one with the whole weight behind it. The faster she runs, the harder.
const SABRE := {"anim": "light_1", "reach": 2.7, "arc": 170, "dmg": 1.25, "post": 14, "wind": 1.0, "rec": 0.3}
const HEW := {"anim": "heavy", "reach": 2.9, "arc": 170, "dmg": 2.3, "post": 34, "wind": 1.0, "rec": 0.4, "heavy": true, "knock": true, "tire": 16.0}
const TRAMPLE := {"anim": "charge", "reach": 1.5, "arc": 90, "dmg": 0.6, "post": 40, "wind": 1.0, "rec": 0.3, "heavy": true, "knock": true}
## Ways to finish an enemy who is broken open, or who will not survive the next blow. Each is a pair of movements made for each other
## in tools/blender/kills.py: "kill_n" for him, "die_n" for the enemy, or "jolt_n" for one who lives through it. What each strike is
## stands in "hits"; when they fall and how far he walks meanwhile, in moves.json. "down": the enemy is thrown on his back.
const KILLS := [
	{"pair": 1, "hits": ["cut"]},
	{"pair": 2, "hits": ["blunt", "cut"]},
	{"pair": 3, "hits": ["blunt", "cut"], "down": true},
	{"pair": 4, "hits": ["cut", "blunt"], "down": true},
]
## From behind, at somebody who has noticed nothing.
const QUIET := {"pair": 0, "hits": ["cut"]}
# Techniques. chain: how many blows of the chain are struck; open: tears a guard aside; shove: throws off balance whatever it was doing; hurl: the axe leaves the hand; tire: breath it costs.
## Out of an ordinary roll; it is the first blow of a new chain.
const CUT := {"anim": "thrust", "reach": 2.5, "arc": 80, "dmg": 1.15, "post": 12, "wind": 0.9, "rec": 0.34, "lunge": 2.4, "chain": 1}
## A heavy blow after one, two, or three and more light ones.
const FINISHERS := [
	{"anim": "backhand", "reach": 2.4, "arc": 140, "dmg": 1.3, "post": 20, "wind": 1.5, "rec": 0.35, "lunge": 1.0, "heavy": true, "open": true, "tire": 12.0},
	{"anim": "sweep", "reach": 2.7, "arc": 360, "dmg": 1.7, "post": 24, "wind": 1.7, "rec": 0.45, "lunge": 0.8, "heavy": true, "knock": true, "tire": 18.0},
	{"anim": "slam", "reach": 2.6, "arc": 90, "dmg": 3.0, "post": 50, "wind": 1.6, "rec": 0.6, "lunge": 1.4, "heavy": true, "pierce": true, "ring": 2.3, "tire": 24.0},
]
# Techniques the skill tree unlocks.
## Twice round, after the whole chain.
const WHIRL := {"anim": "sweep", "reach": 3.0, "arc": 360, "dmg": 1.5, "post": 24, "wind": 1.8, "rec": 0.35, "lunge": 0.6, "heavy": true, "again": true, "tire": 26.0}
const WHIRL_END := {"anim": "sweep", "reach": 3.2, "arc": 360, "dmg": 1.7, "post": 28, "wind": 2.2, "rec": 0.6, "lunge": 0.6, "heavy": true, "knock": true}
## The heavy answer to a parried blow.
const ANSWER := {"anim": "backhand", "reach": 3.4, "arc": 360, "dmg": 2.4, "post": 30, "wind": 1.6, "rec": 0.4, "lunge": 0.8, "heavy": true, "knock": true}
const RAM := {"anim": "charge", "reach": 2.1, "arc": 130, "dmg": 0.6, "post": 26, "wind": 1.0, "rec": 0.35, "lunge": 4.0, "heavy": true, "knock": true, "tire": 16.0}
const LEAP := {"anim": "leap", "reach": 2.4, "arc": 110, "dmg": 2.4, "post": 38, "wind": 1.9, "rec": 0.6, "lunge": 4.5, "heavy": true, "pierce": true, "ring": 1.9, "tire": 22.0}
const SHOVE := {"anim": "shield_dash", "reach": 1.9, "arc": 110, "dmg": 0.25, "post": 16, "wind": 0.25, "rec": 0.35, "lunge": 1.4, "shove": true, "open": true, "tire": 14.0}
const HURL := {"anim": "throw", "reach": 0.0, "arc": 1.0, "dmg": 1.4, "post": 26, "wind": 1.3, "rec": 0.25, "lunge": 0.0, "hurl": true, "tire": 16.0}
## icon, name, keys in order, what it does, the chapter from which a fight teaches it.
const TECHNIQUES := [
	["t_cut", "Rising Cut", ["dodge", "light"], "Out of a roll and straight into the next chain.", 0],
	["t_guard", "Behind the Axe", ["parry"], "Hold it. Blows land on the haft and cost breath, not blood. A red flash goes through.", 1],
	["t_hook", "The Hook", ["light", "heavy"], "The beard of the axe tears a shield or a guard aside.", 1],
	["t_shove", "The Shove", ["parry", "light"], "From behind the axe: stops whoever is about to strike.", 2],
	["t_reap", "The Reaper", ["light", "light", "heavy"], "A full circle that throws down everyone around you.", 3],
	["t_hurl", "The Long Throw", ["parry", "heavy"], "From behind the axe: throw it. It comes back.", 4],
	["t_split", "The Splitter", ["light", "light", "light", "heavy"], "Slow, and it breaks almost any guard there is.", 5],
	["t_leap", "The Woodcutter's Leap", ["sprint", "heavy"], "At a run: down on them from above.", 6],
]

const AXES := [
	{"name": "Field Axe", "dmg": 14.0, "ore": 0, "mesh": "axe_1", "text": "It split wood for six years and men for four."},
	{"name": "Veteran's Axe", "dmg": 18.0, "ore": 5, "mesh": "axe_2", "text": "Reforged edge. Every blow breaks guards faster."},
	{"name": "Silver-Bitten", "dmg": 23.0, "ore": 10, "mesh": "axe_3", "text": "Mine silver in the steel. Charged blows send frost along the ground."},
	{"name": "Mask-Breaker", "dmg": 29.0, "ore": 16, "mesh": "axe_4", "text": "Horn haft, bone bindings. A sprinting attack cuts twice."},
	{"name": "Rauhnacht", "dmg": 36.0, "ore": 24, "mesh": "axe_5", "text": "It hums when the bells do. The last blow of a chain strikes everything around you."},
]

const ABILITY_ORDER := ["chain", "ember", "frost", "hour"]
## Seconds before a power, a leap through the air or a call for help can come again.
const PAUSE := 30.0
## Seconds before a boss does again what cannot be parried: the same thing, by its special; and any two of them, whoever of the bosses
## in the fight did the last one. Vanishing can be parried even less, and is as tiresome.
const PAUSES := {"charge": 26.0, "rocks": 22.0, "ice": 18.0, "light": 18.0, "years": 18.0, "vanish": 20.0, "hard": 8.0}
const ABILITIES := {
	"chain": {"name": "Krampus Chain", "cost": 20.0, "rest": PAUSE, "text": "Drag an enemy to your feet. Ready again after half a minute."},
	"ember": {"name": "Ember Edge", "cost": 35.0, "rest": PAUSE, "text": "The axe burns. More damage, and wounds that keep burning. Ready again after half a minute."},
	"frost": {"name": "Frostbreak", "cost": 45.0, "rest": PAUSE, "text": "Strike the ground and freeze everything near you. Ready again after half a minute."},
	"hour": {"name": "Black Hour", "cost": 90.0, "text": "The world slows. You do not."},
}

## branch, name, what it does; for those beside a limb also the skill they grow from, and for techniques their keys.
## A skill on a limb needs the one before it.
const SKILLS := {
	"b1": ["Blade", "Keen Edge", "Light attacks deal 15% more damage."],
	"b2": ["Blade", "Long Arm", "Heavy attacks reach further and cannot be stopped by shields."],
	"b3": ["Blade", "Wide Eyes", "The parry window is half as long again."],
	"b4": ["Blade", "Mercy Stroke", "Executions restore 25 health."],
	"b5": ["Blade", "Splinter", "The last blow of a chain does double posture damage."],
	"b6": ["Blade", "Headsman", "Heavy attacks kill weakened enemies outright."],
	"w1": ["Winter", "Cold Anger", "You gain 40% more wrath."],
	"w2": ["Winter", "Long Chain", "The chain reaches further and wounds."],
	"w3": ["Winter", "White Fire", "Ember Edge lasts 6 seconds longer."],
	"w4": ["Winter", "Deep Frost", "Frostbreak spreads further and holds longer."],
	"w5": ["Winter", "Midnight", "Black Hour lasts 3 seconds longer, and your blows heal you."],
	"w6": ["Winter", "The Twelfth Night", "Abilities cost a quarter less."],
	"r1": ["Blood", "Thick Hide", "25 more health."],
	"r2": ["Blood", "Deserter's Lungs", "You can dodge more often before you tire."],
	"r3": ["Blood", "Deep Flask", "Carry one more flask."],
	"r4": ["Blood", "Light Feet", "Dodging tires you a third less."],
	"r5": ["Blood", "Blood Price", "Each kill restores 7 health."],
	"r6": ["Blood", "Not Yet", "Once per rest, a killing blow leaves you standing."],
	"b7": ["Blade", "The Mill", "After the whole chain: twice round, and whoever is left standing goes down.", "b5", ["light", "light", "light", "light", "heavy"]],
	"b8": ["Blade", "The Answer", "Parry, then strike heavily: it throws down everyone around you.", "b3", ["parry", "heavy"]],
	"b9": ["Blade", "The Second Tree", "The thrown axe leaps on to another enemy before it comes back.", "b4"],
	"w7": ["Winter", "Cold Iron", "The thrown axe freezes whoever it hits for a moment.", "w2"],
	"w8": ["Winter", "Midwinter Fire", "While Ember Edge burns, every full circle sets those around you alight.", "w3"],
	"w9": ["Winter", "White Breath", "Slip a blow at the last moment, and whoever struck it freezes.", "w4"],
	"r7": ["Blood", "The Ram", "At a run: shoulder first, and down they go.", "r2", ["sprint", "parry"]],
	"r8": ["Blood", "Oak Haft", "Behind the axe, blows cost half as much breath.", "r3"],
	"r9": ["Blood", "Cornered", "Below a third of your health, your blows hit a quarter harder.", "r5"],
	"s1": ["Scavenger", "Dead Men's Pockets", "The fallen sometimes carry silver ore."],
	"s2": ["Scavenger", "Careful Hands", "Every seam gives one more piece of silver."],
	"s3": ["Scavenger", "Nose for Silver", "Silver seams and closed chests nearby show on the compass."],
	"s4": ["Scavenger", "Leftovers", "The fallen sometimes carry a flask."],
	"s5": ["Scavenger", "False Bottom", "You find twice as much in every chest."],
	"s6": ["Scavenger", "Smith's Friend", "Work on the axe takes a quarter less silver."],
	"y1": ["Wayfarer", "Road Legs", "You run faster while nobody is after you."],
	"y2": ["Wayfarer", "Open Ears", "You gain 15% more experience from everything."],
	"y3": ["Wayfarer", "Snow Eyes", "Lost names and wayside crosses show from twice as far."],
	"y4": ["Wayfarer", "Bell Song", "You leave a bell with half your wrath already awake."],
	"y5": ["Wayfarer", "Weather Sense", "The White Wind blows itself out in half the time."],
	"y6": ["Wayfarer", "The Old Paths", "Travel to every bell, even one you have never rung."],
	"m1": ["Merchant", "Haggler", "Everything costs you a tenth less."],
	"m2": ["Merchant", "Heavy Purses", "The fallen carry half as many coins again."],
	"m3": ["Merchant", "Second Helping", "Food, drink and a fresh edge last twice as long."],
	"m4": ["Merchant", "Fair Scales", "Traders pay you half as much again for silver."],
	"m5": ["Merchant", "Hard Head", "Drink goes to your head half as fast, and does you as much good."],
	"m6": ["Merchant", "Made to Measure", "Armor protects you a quarter better."],
	"f1": ["Fisher", "Patient Hand", "The fish bite in half the time."],
	"f2": ["Fisher", "Feel for the Line", "You have half as long again to strike."],
	"f3": ["Fisher", "Second Hook", "Every other fish comes up with a friend."],
	"f4": ["Fisher", "Greased Line", "The line takes a quarter more before it breaks."],
	"f5": ["Fisher", "Friday's Price", "Fish sell for half as much again."],
	"f6": ["Fisher", "The Deep Hole", "The big ones find your hook: pike, and what lives under the pike."],
	"h1": ["Hunter", "Soft Steps", "Animals notice you from a third nearer."],
	"h2": ["Hunter", "Tracker", "Animals nearby show on the compass."],
	"h3": ["Hunter", "Clean Knife", "One more hide, fur or antler from everything you skin."],
	"h4": ["Hunter", "Quick Hands", "You span the crossbow in half the time."],
	"h5": ["Hunter", "Straight Flight", "Your bolts strike half as hard again."],
	"h6": ["Hunter", "Nothing Wasted", "Twice as much meat from every animal."],
	"g1": ["Gambler", "Steady Hand", "Once at every sitting of Six Bones, throw again when nothing counts."],
	"g2": ["Gambler", "Counting Odds", "You see how likely the next throw is to cost you everything."],
	"g3": ["Gambler", "Deep Pockets", "Play for 50 coins. The others bring more to the table, too."],
	"g4": ["Gambler", "Good Loser", "Whoever beats you pushes a third of your stake back."],
	"g5": ["Gambler", "Lead in the Bone", "One of your six dice likes to show a one."],
	"g6": ["Gambler", "Fortune's Friend", "You win half as much again, and learn twice as much from it."],
}


# ---- Trade ----

## What can be bought. kind: weapon, body and arms are kept and worn; food, drink and edge last a while, one of each at a time;
## now works at the counter, and so does a service, which nobody can carry away. gives: guard (part of a blow kept off), brace (breath a blocked blow does not cost), breath (more of it),
## wind (how fast breath comes back), hp, dmg, heal (how much faster wounds close), wrath (gained), open (blows hurt more).
## A weapon's dmg, post, wind, rec and reach stand beside those of the axe; what the smith makes of the axe counts for all of them.
const GOODS := {
	"axe": {"kind": "weapon", "name": "The axe", "price": 0, "text": ""},
	"estoc": {"kind": "weapon", "name": "Estoc", "price": 150, "mesh": "antique_estoc", "dmg": 0.84, "post": 0.7, "wind": 1.14, "rec": 0.84, "reach": 0.35, "text": "A long, stiff blade made to find the gaps in armor. Quick, and it reaches far, but it breaks no one's guard in a hurry."},
	"mace": {"kind": "weapon", "name": "Flanged Mace", "price": 180, "mesh": "ornate_medieval_mace", "dmg": 0.94, "post": 1.45, "wind": 0.97, "rec": 1.0, "reach": -0.15, "text": "Some officer's pride, once. It cuts nothing. Whoever it hits forgets how to stand."},
	"hammer": {"kind": "weapon", "name": "War Hammer", "price": 240, "mesh": "ornate_war_hammer", "dmg": 1.24, "post": 1.3, "wind": 0.84, "rec": 1.18, "reach": 0.0, "text": "It is slow to rise and slow to come back. In between, there is very little that can be done about it."},
	"jack": {"kind": "body", "name": "Quilted Jack", "price": 70, "gives": {"guard": 0.06}, "text": "Eleven layers of linen, stitched by somebody patient."},
	"buff": {"kind": "body", "name": "Buff Coat", "price": 170, "gives": {"guard": 0.11}, "text": "Ox hide, cured in oil until a sword only annoys it. Half of Europe was fought over in coats like this."},
	"plate": {"kind": "body", "name": "Breastplate", "price": 340, "gives": {"guard": 0.18, "wind": -0.15}, "text": "Breast and back in good Augsburg steel. There is a dent over the heart, from the inside."},
	"bracers": {"kind": "arms", "name": "Leather Bracers", "price": 50, "gives": {"brace": 0.12}, "text": "Boiled leather for the forearms. The haft bites less when a blow lands on it."},
	"vambraces": {"kind": "arms", "name": "Steel Vambraces", "price": 140, "gives": {"brace": 0.25, "guard": 0.03}, "text": "Two plates and four straps for each arm. Whoever wore them last took good care of them."},
	"bread": {"kind": "food", "name": "Bread and Cheese", "price": 3, "gives": {"hp": 10}, "text": "Rye bread, mountain cheese, an onion. You have marched on less."},
	"gingerbread": {"kind": "food", "name": "Gingerbread", "price": 5, "gives": {"wrath": 0.2}, "text": "Honey, cloves and pepper, cut in the shape of a star. Liesl eats the points first."},
	"soup": {"kind": "food", "name": "Barley Soup", "price": 6, "gives": {"hp": 15, "breath": 10}, "text": "There is a ham bone in it, somewhere. Do not be rude about it."},
	"ham": {"kind": "food", "name": "Smoked Ham", "price": 10, "gives": {"hp": 30}, "text": "A year in the chimney over beech smoke. It was meant for the feast."},
	"ale": {"kind": "drink", "name": "Dark Ale", "price": 3, "gives": {"wind": 0.25}, "drunk": 0.4, "text": "Winter ale, black as the lake. Your breath comes back easier, and your worries later."},
	"wine": {"kind": "drink", "name": "Mulled Wine", "price": 6, "gives": {"heal": 1.0, "hp": 10}, "drunk": 0.55, "text": "Red wine with cinnamon and orange peel, hot enough to hurt. Wounds close twice as fast."},
	"schnapps": {"kind": "drink", "name": "Gentian Schnapps", "price": 8, "gives": {"dmg": 0.12, "open": 0.1}, "drunk": 0.8, "text": "Dug out of the mountain by the root, and it tastes like it. You hit harder. You also notice less when you are hit."},
	"tea": {"kind": "food", "name": "Thyme Tea", "price": 5, "gives": {"breath": 15, "heal": 0.5}, "text": "Thyme, ribwort and honey. It opens the chest, Hanne says, and closes the rest."},
	"root": {"kind": "now", "name": "Bitter Root", "price": 3, "sober": true, "text": "Chew it and do not ask. Your head will be clear before your mouth forgives you."},
	"refill": {"kind": "now", "name": "Fill the Flasks", "price": 6, "fill": true, "text": "Every flask you carry, filled to the neck."},
	"whetstone": {"kind": "edge", "name": "Whetstone", "price": 8, "gives": {"dmg": 0.08}, "text": "A slip of blue stone from Belgium, good for one long evening. A fresh edge bites deeper."},
	"round": {"kind": "service", "icon": "ale", "name": "A Round for the Table", "price": 8, "text": "Six mugs, and six people who suddenly remember something. One of them has seen a place that is not on your map."},
	"bath": {"kind": "service", "icon": "spring", "name": "A Hot Bath", "price": 9, "text": "A tub, a kettle, a brush, and somebody who does not ask where the scars are from. You come out of it as a different man."},
	"lesson": {"kind": "service", "icon": "fist", "name": "An Hour with the Sword-Master", "price": 25, "text": "He has buried three pupils and is ashamed of every one of them. You get up again more often than they did."},
	"candle": {"kind": "now", "name": "Blessed Candle", "price": 10, "wrath": 60.0, "text": "Lit at both ends of Advent, it says on the paper. Hold it until it goes out, and you remember exactly what you are angry about."},
	"crossbow": {"kind": "tool", "name": "Hunting Crossbow", "price": 90, "dmg": 30.0, "text": "Ash, horn and a steel bow. Hold {aim} to raise it. An animal that has not noticed you falls to a single bolt."},
	"bolt": {"kind": "ammo", "name": "Crossbow Bolts", "price": 6, "pack": 6, "text": "Six in a bundle, with goose feathers. Skin what you shoot, and you get them back."},
	"hook": {"kind": "tool", "name": "Hook and Line", "price": 12, "text": "Horsehair, a float, and a hook made from a needle. There are holes in the ice on every lake, close to the shore, and no two lakes hold the same fish."},
	"horseshoe": {"kind": "tool", "name": "Winter Horseshoes", "price": 90, "text": "Four studs on each, sharp as teeth. Whatever horse you ride, she stops fighting the ice, and her gallop lasts a third longer."},
	"map": {"kind": "tool", "icon": "chart", "name": "The Drovers' Map", "price": 70, "text": "Every place between the two cities where a man can sleep under a roof, drawn by people who had to find them in the dark. It goes straight onto your own map."},
	"apples": {"kind": "trim", "name": "Red Apples", "price": 5, "text": "Kept in straw since October. They were hanging on trees like this before anything else did."},
	"brass_star": {"kind": "trim", "name": "Brass Star", "price": 25, "text": "Eight points, filed by hand after the forge was closed. For the very top."},
	"straws": {"kind": "trim", "name": "Straw Stars", "price": 6, "text": "Rye straw, soaked, split and tied with thread. Rosa makes them when she cannot sleep, so there are plenty."},
	"wafers": {"kind": "trim", "name": "Stamped Wafers", "price": 8, "text": "White as paper and as thin, with a lamb pressed into each. They are not blessed. You may eat the broken ones."},
	"nuts": {"kind": "trim", "name": "Gilded Walnuts", "price": 16, "text": "A dozen, with real leaf on them. He has written down what the leaf cost him."},
	"roses": {"kind": "trim", "name": "Paper Roses", "price": 10, "text": "Folded by those who lie in the back room and may not get up yet. The money goes to them."},
	"beads": {"kind": "trim", "name": "Glass Beads", "price": 13, "text": "Blown thin beyond the mountains and silvered inside. He started out with sixty. The road was bad."},
	"tapers": {"kind": "trim", "name": "Tree Candles", "price": 10, "text": "Twelve small ones of clean wax. Never leave the room while they burn."},
	"venison": {"kind": "meat", "name": "Venison", "sells": 2, "cooks": "roast", "text": "Dark, lean, and still warm. It wants a fire."},
	"hare": {"kind": "meat", "name": "Hare", "sells": 2, "cooks": "stew", "text": "Small, and all of it legs."},
	"hide": {"kind": "pelt", "name": "Deer Hide", "sells": 3, "text": "Thick winter hair. Somebody will be warm in it."},
	"fox": {"kind": "pelt", "name": "Fox Fur", "sells": 4, "text": "Red as a coal. The burgomaster's wife would have worn it to church."},
	"wolf": {"kind": "pelt", "name": "Wolf Pelt", "sells": 5, "text": "Grey, thick, and it smells of dog. Whoever wears it is left alone in the inn."},
	"blackfox": {"kind": "pelt", "name": "Black Fox Fur", "sells": 20, "text": "Not dyed. Breathe on it and there is silver underneath."},
	"crown": {"kind": "pelt", "name": "The White Antlers", "sells": 32, "text": "Sixteen points. Held up to a candle, there is the shadow of a cross between them. It may be the candle."},
	"fang": {"kind": "pelt", "name": "Old Grimm's Fang", "sells": 13, "text": "As long as a finger, and worn down on one side. From chewing iron, they will say at the inn."},
	"antlers": {"kind": "pelt", "name": "Antlers", "sells": 5, "text": "Twelve points. In this valley people look twice before they hang such a thing over a door."},
	"char": {"kind": "fish", "name": "Char", "sells": 2, "cooks": "fried", "text": "Red belly, white fins. It only lives where the water never gets warm."},
	"trout": {"kind": "fish", "name": "Lake Trout", "sells": 2, "cooks": "fried", "text": "Silver, with black crosses along the side."},
	"whitefish": {"kind": "fish", "name": "Whitefish", "sells": 2, "cooks": "fried", "text": "The bread of the lake. Everybody in the valley grew up on it."},
	"burbot": {"kind": "fish", "name": "Burbot", "sells": 2, "cooks": "fried", "text": "Spawns at midwinter and looks like a bad dream. The liver is worth the rest of it."},
	"perch": {"kind": "fish", "name": "Perch", "sells": 2, "cooks": "fried", "text": "Green, with dark bars and a back full of needles. It bites like somebody with a grudge."},
	"grayling": {"kind": "fish", "name": "Grayling", "sells": 2, "cooks": "fried", "text": "It carries a sail on its back, and smells of thyme. Nobody knows why."},
	"zander": {"kind": "fish", "name": "Zander", "sells": 3, "cooks": "fried", "text": "Eyes like two coins in deep water. It sees you long before you see it."},
	"eel": {"kind": "fish", "name": "Eel", "sells": 3, "cooks": "fried", "text": "Nobody has ever seen a young one. Brother Ambros says that they are made of mud."},
	"huchen": {"kind": "fish", "name": "Huchen", "sells": 8, "cooks": "fried", "text": "The red king of the cold rivers, as long as a child of ten. How it came into a lake is a question for the lake."},
	"pike": {"kind": "fish", "name": "Pike", "sells": 4, "cooks": "fried", "text": "As long as an arm, and most of that is teeth."},
	"waller": {"kind": "fish", "name": "The Old Waller", "sells": 13, "cooks": "fried", "text": "A catfish with a head like a bucket, older than the church bell. Fishermen are not believed when they talk about it."},
	"roast": {"kind": "food", "name": "Roast Venison", "gives": {"hp": 35, "wind": 0.1}, "text": "Turned slowly, with juniper. For as long as it lasts, nothing is wrong."},
	"stew": {"kind": "food", "name": "Hare Stew", "gives": {"hp": 20, "heal": 0.5}, "text": "Hare, an onion and snow water. Better than it has any right to be."},
	"fried": {"kind": "food", "name": "Fish from the Coals", "gives": {"breath": 20, "wrath": 0.1}, "text": "Blackened outside, white inside. Mind the bones."},
	"juniper": {"kind": "herb", "name": "Juniper Berries", "price": 4, "sells": 1, "text": "Blue, with a bloom on them like breath on a window. Two years they hang there before they are ripe."},
	"mugwort": {"kind": "herb", "name": "Mugwort", "price": 4, "sells": 1, "text": "Soldiers put it in their boots, women put it under the pillow. Nobody has ever been able to say why it works."},
	"xrose": {"kind": "herb", "name": "Christmas Rose", "sells": 2, "text": "White, and open in the deepest snow. A pinch of the root helps the heart. Two pinches stop it."},
	"resin": {"kind": "herb", "name": "Spruce Resin", "price": 6, "sells": 2, "text": "The poor man's incense. On hot coals it smells of church and forest at once."},
	"pipe": {"kind": "tool", "name": "Clay Pipe", "price": 9, "text": "White clay, as long as a hand. Fill it with whatever you have picked or bought: every herb does something else."},
	"tobacco": {"kind": "leaf", "name": "Untaxed Tobacco", "price": 8, "text": "It came over the pass at night, under a load of cabbages. It still smells of both."},
	"coltsfoot": {"kind": "leaf", "name": "Coltsfoot", "price": 6, "text": "Yellow flowers in March, and leaves like the print of a hoof. Old people smoke it for the chest."},
	"sage": {"kind": "leaf", "name": "Dried Sage", "price": 6, "text": "From a monastery garden, and the monks do not know it."},
	"witchleaf": {"kind": "leaf", "name": "Witchleaf", "price": 16, "text": "It grows only where something is buried. The smuggler picks it with gloves on, and does not smoke it himself."},
	"pipe_juniper": {"kind": "pipe", "name": "A Pipe of Juniper", "gives": {"breath": 15}, "text": "Sharp as a winter morning. You could walk to the sea."},
	"pipe_mugwort": {"kind": "pipe", "name": "A Pipe of Mugwort", "gives": {"wind": 0.15}, "text": "Bitter, and very calm."},
	"pipe_resin": {"kind": "pipe", "name": "A Pipe of Resin", "gives": {"guard": 0.05}, "text": "Like smoking a church. The skin goes a little numb."},
	"pipe_xrose": {"kind": "pipe", "name": "A Pipe of Christmas Rose", "gives": {"dmg": 0.10, "open": 0.08}, "text": "The heart beats twice as hard. It was not made for that."},
	"pipe_tobacco": {"kind": "pipe", "name": "A Pipe of Tobacco", "gives": {"wrath": 0.20}, "text": "It tastes of the war. That is why it works."},
	"pipe_coltsfoot": {"kind": "pipe", "name": "A Pipe of Coltsfoot", "gives": {"heal": 0.5}, "text": "Mild, and a little sweet. The cough goes first, and then the rest."},
	"pipe_sage": {"kind": "pipe", "name": "A Pipe of Sage", "gives": {"brace": 0.15}, "text": "The hands stop shaking."},
	"pipe_witchleaf": {"kind": "pipe", "name": "A Pipe of Witchleaf", "gives": {"dmg": 0.12, "wrath": 0.25, "open": 0.10}, "drunk": 0.8, "text": "The trees lean over to listen. Hold on to something."},
	"smoke": {"kind": "smoke", "name": "Smoke in the Coat", "gives": {"guard": 0.06, "heal": 0.5, "breath": 10}, "text": "Juniper, mugwort, resin and a rose. It hangs in the cloth for a while, and some things do not like it."},
	"ore": {"kind": "now", "name": "Silver Ore", "price": 10, "ore": 1, "text": "From the Kaltental mine. The peddler does not say who dug it."},
}
## Who sells what, and what they say about themselves. Whoever buys silver pays in coin.
const SHOPS := {
	"korbinian": {"name": "Korbinian's Forge", "goods": {"Weapons": ["estoc", "mace", "hammer"], "For the hunt": ["crossbow", "bolt"], "For the road": ["horseshoe"], "Armor": ["jack", "buff", "plate", "bracers", "vambraces"], "For your time": ["lesson"], "For the tree": ["brass_star"]}, "tables": ["mill"]},
	"ottilie": {"name": "Ottilie's Inn", "goods": {"Food": ["bread", "gingerbread", "soup", "ham"], "Drink": ["ale", "wine", "schnapps", "round"], "For your time": ["bath"], "For the tree": ["apples"]}, "tables": ["bones", "house"], "takes": ["meat", "fish"]},
	"hanne": {"name": "Hanne's Still-Room", "goods": {"Draughts": ["refill", "tea", "root"]}, "takes": ["herb"]},
	"rosa": {"name": "The Salt Star", "goods": {"Food": ["bread", "gingerbread", "soup", "ham"], "Drink": ["ale", "wine", "schnapps", "round"], "For your time": ["bath"], "For the tree": ["straws"]}, "tables": ["bones", "house"], "takes": ["meat", "fish"]},
	"lorenz": {"name": "Lorenz, Salt and Steel", "goods": {"Weapons": ["estoc", "mace", "hammer"], "For the hunt": ["crossbow", "bolt"], "For the road": ["horseshoe"], "Armor": ["jack", "buff", "plate", "bracers", "vambraces"], "Odds and ends": ["whetstone", "ore"], "For your time": ["lesson"], "For the tree": ["nuts"]}, "takes": ["pelt"]},
	"barbara": {"name": "Barbara's Bath-House", "goods": {"For your time": ["bath"], "Draughts": ["refill", "tea", "root"], "For the tree": ["roses"]}, "takes": ["herb"]},
	"ilse": {"name": "The Last Inn", "goods": {"Food": ["bread", "soup", "ham"], "Drink": ["ale", "wine", "schnapps", "round"], "For your time": ["bath"]}, "tables": ["house", "mill"], "takes": ["meat", "fish"]},
	"jakob": {"name": "Jakob the Hunter", "goods": {"For the hunt": ["crossbow", "bolt", "hook"], "Odds and ends": ["whetstone", "candle"]}, "takes": ["pelt", "meat"]},
	"st_bread": {"name": "The Baker's Stall", "goods": {"Food": ["bread", "gingerbread", "soup", "ham"], "For the tree": ["wafers"]}, "takes": ["meat", "fish"]},
	"st_arms": {"name": "The Armourer's Stall", "goods": {"Weapons": ["estoc", "mace", "hammer"], "Armor": ["jack", "buff", "plate", "bracers", "vambraces"], "Odds and ends": ["whetstone", "ore"], "For your time": ["lesson"]}},
	"st_hunt": {"name": "The Furrier's Stall", "goods": {"For the hunt": ["crossbow", "bolt", "hook"]}, "takes": ["pelt", "meat", "fish"]},
	"st_herbs": {"name": "Roots and Candles", "goods": {"Draughts": ["refill", "tea", "root"], "Odds and ends": ["candle"], "For the tree": ["tapers"]}, "takes": ["herb"]},
	"st_ale": {"name": "The Ale Stall", "goods": {"Drink": ["ale", "wine", "schnapps", "round"]}, "tables": ["bones", "house", "mill"]},
	"smuggler": {"name": "Under the Cloak", "goods": {"To smoke": ["tobacco", "coltsfoot", "sage", "witchleaf", "juniper", "mugwort", "resin"], "Odds and ends": ["pipe"]}, "takes": ["herb"]},
	"peddler": {"name": "Ignaz the Peddler", "goods": {"Odds and ends": ["map", "pipe", "hook", "bolt", "whetstone", "candle", "ore"], "For the tree": ["beads"]}, "takes": ["herb", "pelt"], "tables": ["bones"]},
}
const GEAR := ["weapon", "body", "arms"]
## What is bought once and kept, worn or not.
const KEPT := ["weapon", "body", "arms", "tool"]
## Seconds that a meal, a drink or a fresh edge lasts.
const LASTS := 600.0
## More than this, and he cannot take another drop.
const FULL := 2.0


static func asks(id: String) -> int:
	return maxi(roundi(GOODS[id].price * (0.9 if Game.has("m1") else 1.0)), 1)


## Coins for something shot or caught.
static func fetches(id: String) -> int:
	return roundi(GOODS[id].sells * (1.5 if GOODS[id].kind == "fish" and Game.has("f5") else 1.0) * (1.5 if Nights.on(7) else 1.0))


static func coins(n: int) -> String:
	return "1 coin" if n == 1 else "%d coins" % n


## Coins for a piece of silver ore.
static func pays() -> int:
	return 3 if Game.has("m4") else 2


## The skill that has to be learned first, or "".
static func needs(id: String) -> String:
	if SKILLS[id].size() > 3:
		return SKILLS[id][3]
	return "" if id[1] == "1" else id[0] + str(int(id[1]) - 1)


static func can_learn(id: String) -> bool:
	return not Game.has(id) and (needs(id) == "" or Game.has(needs(id)))


## Silver for the next axe.
static func forging() -> int:
	return ceili(AXES[Game.state.axe].ore * (0.75 if Game.has("s6") else 1.0))

const FOES := {
	"runner": {"who": "percht_runner", "name": "Percht Runner", "hp": 48, "post": 34, "speed": 5.6, "weapon": "sickle", "xp": 14, "idle": "prowl", "size": 1.0, "rest": [0.5, 1.4], "evades": 0.5,
		"moves": [{"anim": "light_1", "reach": 2.0, "arc": 100, "dmg": 11, "wind": 0.42, "rec": 0.5, "lunge": 2.2, "next": 1, "w": 3}, {"anim": "light_2", "reach": 2.0, "arc": 100, "dmg": 11, "wind": 0.7, "rec": 0.7, "lunge": 1.2, "w": 0}, {"anim": "leap", "reach": 2.0, "arc": 100, "dmg": 18, "wind": 1.15, "rec": 0.8, "lunge": 5.5, "far": 6.5, "w": 2, "knock": true}]},
	"reaver": {"who": "percht_reaver", "name": "Percht Reaver", "hp": 82, "post": 55, "speed": 3.9, "weapon": "cleaver", "xp": 22, "idle": "stance", "size": 1.04, "rest": [0.7, 1.9], "guards": 0.35,
		"moves": [{"anim": "light_1", "reach": 2.3, "arc": 110, "dmg": 15, "wind": 0.36, "rec": 0.5, "lunge": 1.6, "next": 1, "w": 3}, {"anim": "light_2", "reach": 2.3, "arc": 120, "dmg": 15, "wind": 0.6, "rec": 0.5, "lunge": 1.2, "next": 2, "w": 1}, {"anim": "heavy", "reach": 2.5, "arc": 90, "dmg": 24, "wind": 0.42, "rec": 0.9, "lunge": 1.8, "w": 2}]},
	"shield": {"who": "percht_shield", "name": "Percht Shieldbearer", "hp": 95, "post": 85, "speed": 3.2, "weapon": "cleaver", "xp": 28, "idle": "shield", "size": 1.05, "rest": [0.9, 2.2], "shield": true,
		"moves": [{"anim": "shield_dash", "reach": 1.9, "arc": 110, "dmg": 12, "wind": 0.10, "rec": 0.6, "lunge": 2.6, "far": 4.0, "w": 2, "next": 1}, {"anim": "heavy", "reach": 2.4, "arc": 90, "dmg": 22, "wind": 0.42, "rec": 1.0, "lunge": 1.4, "w": 3}]},
	"ringer": {"who": "percht_ringer", "name": "Bellringer", "hp": 62, "post": 45, "speed": 3.0, "weapon": "bell_staff", "xp": 34, "idle": "boss_idle", "size": 1.0, "rest": [1.6, 3.0], "keep": 9.0,
		"moves": [{"anim": "sweep", "reach": 3.0, "arc": 150, "dmg": 16, "wind": 0.9, "rec": 0.9, "lunge": 0.5, "w": 2}, {"anim": "bell", "special": "ring", "wind": 0.8, "rec": 0.6, "far": 40.0, "min": 5.0, "w": 6}]},
	"brute": {"who": "percht_brute", "name": "Percht Brute", "hp": 230, "post": 130, "speed": 3.1, "weapon": "great_hammer", "xp": 70, "idle": "boss_idle", "size": 1.12, "rest": [0.9, 1.8], "armor": true,
		"moves": [{"anim": "slam", "reach": 3.1, "arc": 80, "dmg": 34, "wind": 1.0, "rec": 1.1, "lunge": 1.4, "ring": 2.6, "hard": true, "knock": true, "w": 3}, {"anim": "sweep", "reach": 3.2, "arc": 170, "dmg": 26, "wind": 0.95, "rec": 0.7, "lunge": 1.2, "next": 2, "w": 3}, {"anim": "backhand", "reach": 3.2, "arc": 170, "dmg": 24, "wind": 0.9, "rec": 1.0, "lunge": 1.0, "w": 1}, {"anim": "leap", "reach": 2.6, "arc": 360, "dmg": 32, "wind": 0.95, "rec": 1.1, "lunge": 7.0, "far": 8.5, "ring": 3.0, "hard": true, "knock": true, "w": 2}]},
	"marksman": {"who": "percht_marksman", "name": "Percht Marksman", "hp": 50, "post": 35, "speed": 3.6, "weapon": "musket", "xp": 26, "idle": "shoot_idle", "size": 1.0, "rest": [1.4, 2.6], "keep": 13.0, "evades": 0.4,
		"moves": [{"anim": "shoot", "special": "shot", "dmg": 22, "wind": 1.0, "rec": 1.8, "aim": 1.15, "far": 34.0, "min": 3.5, "w": 5}, {"anim": "backhand", "reach": 2.0, "arc": 110, "dmg": 9, "wind": 0.9, "rec": 0.8, "lunge": 0.8, "w": 1, "knock": false}]},
	"guard": {"who": "man_1", "name": "Voss's Hunter", "hp": 70, "post": 50, "speed": 4.2, "weapon": "wooden_handle_saber", "xp": 24, "idle": "stance", "size": 1.0, "rest": [0.6, 1.6], "guards": 0.4, "evades": 0.25,
		"moves": [{"anim": "light_1", "reach": 2.2, "arc": 100, "dmg": 14, "wind": 0.38, "rec": 0.5, "lunge": 1.5, "next": 1, "w": 3}, {"anim": "light_2", "reach": 2.2, "arc": 110, "dmg": 14, "wind": 0.6, "rec": 0.6, "lunge": 1.0, "w": 0}, {"anim": "thrust", "reach": 2.7, "arc": 50, "dmg": 20, "wind": 0.28, "rec": 0.8, "lunge": 2.4, "far": 3.6, "w": 2}]},
	"smith": {"who": "korbinian", "name": "Korbinian", "hp": 900, "post": 300, "speed": 4.0, "weapon": "great_hammer", "xp": 0, "idle": "stance", "size": 1.0, "rest": [0.6, 1.4], "armor": true,
		"moves": [{"anim": "slam", "reach": 2.8, "arc": 90, "dmg": 34, "wind": 1.2, "rec": 0.7, "lunge": 1.6, "w": 2}, {"anim": "sweep", "reach": 2.8, "arc": 170, "dmg": 26, "wind": 1.1, "rec": 0.6, "lunge": 1.0, "w": 3}]},
	# They have no eyes. They come to whatever they hear, and forget whoever goes quiet
	"beak": {"who": "beak", "name": "Beaked One", "hp": 88, "post": 50, "speed": 5.4, "weapon": "shears", "xp": 30, "idle": "lurk", "size": 1.04, "rest": [0.5, 1.5], "blind": true, "evades": 0.2,
		"moves": [{"anim": "light_1", "reach": 2.4, "arc": 100, "dmg": 14, "wind": 0.42, "rec": 0.4, "lunge": 1.8, "next": 1, "w": 3}, {"anim": "light_2", "reach": 2.4, "arc": 110, "dmg": 14, "wind": 0.66, "rec": 0.6, "lunge": 1.2, "w": 0}, {"anim": "thrust", "reach": 3.0, "arc": 45, "dmg": 23, "wind": 0.28, "rec": 0.8, "lunge": 3.2, "far": 4.6, "hard": true, "w": 2}]},
	# Named hunts
	"hunt_1": {"base": "brute", "name": "Old Schab, the Bell-Eater", "hp": 420, "xp": 160, "size": 1.25},
	"hunt_2": {"base": "runner", "name": "The Seven-Toed Twin", "hp": 210, "post": 90, "xp": 150, "size": 1.12, "speed": 6.4, "rest": [0.2, 0.7]},
	"hunt_3": {"base": "shield", "name": "The Tollkeeper", "hp": 340, "post": 190, "xp": 180, "size": 1.2, "speed": 3.9},
	"hunt_4": {"base": "reaver", "name": "Mother Tallow", "hp": 380, "post": 160, "xp": 200, "size": 1.22, "speed": 4.7, "rest": [0.3, 1.0]},
	# On the notice boards, and those who ride with them (wanted.gd)
	"robber": {"base": "guard", "who": "man_1", "name": "Robber", "human": true},
	"poacher": {"base": "marksman", "who": "farmer_b", "name": "Poacher", "human": true},
	"out_caspar": {"base": "guard", "who": "soldier", "name": "Caspar Rohm", "hp": 250, "post": 120, "xp": 120, "size": 1.03, "speed": 4.6, "human": true, "yields": true},
	"out_vroni": {"base": "runner", "who": "wife_a", "name": "Red Vroni", "hp": 200, "post": 90, "xp": 120, "human": true, "yields": true, "idle": "stance"},
	"out_gori": {"base": "guard", "who": "farmer_b", "name": "Lame Gori", "hp": 240, "post": 110, "xp": 120, "weapon": "boar_spear", "speed": 3.8, "human": true, "yields": true},
	"out_pater": {"base": "gravekeeper", "who": "man_2", "name": "The False Priest", "hp": 230, "post": 120, "xp": 130, "weapon": "crozier", "size": 1.0, "human": true, "yields": true},
	"out_schinder": {"base": "reaver", "who": "farmer_a", "name": "The Knacker", "hp": 280, "post": 130, "xp": 140, "size": 1.05, "speed": 4.4, "human": true, "yields": true},
	"out_wolf": {"base": "brute", "who": "man_1", "name": "Sergeant Wolf", "hp": 360, "post": 170, "xp": 160, "size": 1.06, "human": true, "yields": true},
	# Chiefs of the camps beyond the valley
	"chief_1": {"base": "reaver", "name": "The Hangman's Boy", "hp": 300, "post": 140, "xp": 140, "size": 1.18, "speed": 4.6, "rest": [0.4, 1.2]},
	"chief_2": {"base": "shield", "name": "Iron Magdalen", "hp": 340, "post": 200, "xp": 160, "size": 1.18, "speed": 3.7},
	"chief_3": {"base": "runner", "name": "The Famished", "hp": 230, "post": 95, "xp": 160, "size": 1.14, "speed": 6.2, "rest": [0.3, 0.9]},
	"chief_4": {"base": "brute", "name": "The Last Guest", "hp": 460, "post": 190, "xp": 200, "size": 1.24},
	# Bosses
	"habergeiss": {"who": "habergeiss", "name": "The Habergeiss", "title": "Goat of the Long Night", "boss": true, "hp": 760, "post": 160, "speed": 4.6, "weapon": "", "xp": 220, "idle": "lurk", "size": 1.05, "rest": [0.5, 1.2], "armor": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "claw", "reach": 2.9, "arc": 130, "dmg": 19, "wind": 0.9, "rec": 0.4, "lunge": 2.4, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.0, "arc": 170, "dmg": 20, "wind": 0.95, "rec": 0.7, "lunge": 1.4, "w": 2},
			{"anim": "leap", "reach": 2.8, "arc": 360, "dmg": 28, "wind": 0.95, "rec": 0.8, "lunge": 9.0, "far": 11.0, "min": 3.5, "ring": 2.8, "hard": true, "knock": true, "w": 5}, {"anim": "grab", "reach": 2.4, "arc": 70, "dmg": 34, "wind": 0.7, "rec": 1.2, "lunge": 2.8, "hard": true, "knock": true, "w": 2},
			{"anim": "roar", "special": "vanish", "wind": 1.0, "rec": 0.3, "far": 40.0, "w": 5}, {"anim": "claw", "reach": 2.9, "arc": 130, "dmg": 18, "wind": 1.3, "rec": 0.15, "lunge": 3.0, "next": 1, "w": 4}]},
	"overman": {"who": "overman", "name": "The Overman", "title": "He Who Keeps the Deep Shift", "boss": true, "hp": 1150, "post": 210, "speed": 3.3, "weapon": "great_hammer", "xp": 300, "idle": "boss_idle", "size": 1.08, "rest": [0.5, 1.3], "armor": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "sweep", "reach": 3.4, "arc": 180, "dmg": 26, "wind": 0.95, "rec": 0.35, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.4, "arc": 180, "dmg": 24, "wind": 0.95, "rec": 0.6, "lunge": 1.2, "w": 1},
			{"anim": "slam", "reach": 3.4, "arc": 80, "dmg": 38, "wind": 0.9, "rec": 1.2, "lunge": 1.8, "ring": 3.2, "hard": true, "knock": true, "w": 4, "fx": "quake"}, {"anim": "leap", "reach": 3.0, "arc": 360, "dmg": 36, "wind": 0.85, "rec": 1.1, "lunge": 9.0, "far": 11.0, "min": 4.0, "ring": 3.6, "hard": true, "knock": true, "w": 3, "fx": "quake"},
			{"anim": "stomp", "special": "rocks", "wind": 0.9, "rec": 0.8, "far": 40.0, "w": 4}, {"anim": "charge", "special": "charge", "dmg": 32, "wind": 1.0, "rec": 0.9, "far": 20.0, "min": 5.0, "hard": true, "knock": true, "w": 5}]},
	"perchta": {"who": "perchta", "name": "Frau Perchta", "title": "The Bright Face", "boss": true, "hp": 1000, "post": 180, "speed": 4.4, "weapon": "scythe", "xp": 0, "idle": "boss_idle", "size": 1.0, "rest": [0.4, 1.1], "armor": true, "holds": true,
		"phases": [[0, 1, 2, 3, 4]],
		"moves": [{"anim": "sweep", "reach": 3.6, "arc": 190, "dmg": 24, "wind": 1.0, "rec": 0.3, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.6, "arc": 190, "dmg": 24, "wind": 1.0, "rec": 0.7, "lunge": 1.4, "w": 1}, {"anim": "thrust", "reach": 3.8, "arc": 45, "dmg": 26, "wind": 0.22, "rec": 0.8, "lunge": 3.6, "far": 5.5, "w": 3},
			{"anim": "bless", "special": "shards", "dmg": 14, "wind": 1.9, "rec": 0.4, "far": 40.0, "min": 5.0, "w": 5}, {"anim": "slam", "special": "ice", "dmg": 28, "wind": 0.9, "rec": 0.8, "far": 30.0, "w": 4, "hard": true, "knock": true}]},
	"perchta_crone": {"who": "perchta_crone", "name": "Frau Perchta", "title": "The Belly-Slitter", "boss": true, "hp": 1100, "post": 190, "speed": 5.6, "weapon": "scythe", "xp": 380, "idle": "lurk", "size": 1.05, "rest": [0.2, 0.7], "armor": true,
		"phases": [[0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "claw", "reach": 3.3, "arc": 150, "dmg": 22, "wind": 1.15, "rec": 0.2, "lunge": 3.0, "next": 1, "w": 4}, {"anim": "sweep", "reach": 3.6, "arc": 190, "dmg": 25, "wind": 1.2, "rec": 0.25, "lunge": 2.0, "next": 2, "w": 2}, {"anim": "backhand", "reach": 3.6, "arc": 190, "dmg": 27, "wind": 1.0, "rec": 0.8, "lunge": 1.6, "w": 1},
			{"anim": "leap", "reach": 3.0, "arc": 360, "dmg": 32, "wind": 1.05, "rec": 0.7, "lunge": 10.0, "far": 12.0, "min": 4.0, "ring": 3.2, "hard": true, "knock": true, "w": 4, "fx": "ice"}, {"anim": "roar", "special": "vanish", "wind": 1.3, "rec": 0.2, "far": 40.0, "w": 3}, {"anim": "slam", "special": "ice", "dmg": 28, "wind": 1.1, "rec": 0.6, "far": 30.0, "w": 4, "hard": true, "knock": true}]},
	"beak_mother": {"who": "beak_mother", "name": "The Long Beak", "title": "Who Has Come for the Bread", "boss": true, "hp": 1450, "post": 200, "speed": 5.2, "weapon": "shears", "xp": 390, "idle": "lurk", "size": 1.24, "rest": [0.3, 0.9], "armor": true, "blind": true, "calls": ["beak"],
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "light_1", "reach": 3.0, "arc": 110, "dmg": 19, "wind": 0.48, "rec": 0.14, "lunge": 2.2, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.2, "arc": 180, "dmg": 22, "wind": 0.95, "rec": 0.6, "lunge": 1.6, "w": 2}, {"anim": "thrust", "reach": 3.8, "arc": 40, "dmg": 30, "wind": 0.26, "rec": 0.9, "lunge": 4.6, "far": 6.5, "hard": true, "w": 3},
			{"anim": "sweep", "reach": 3.3, "arc": 200, "dmg": 24, "wind": 1.0, "rec": 0.35, "lunge": 1.8, "next": 1, "w": 3}, {"anim": "leap", "reach": 2.8, "arc": 360, "dmg": 30, "wind": 1.05, "rec": 0.8, "lunge": 9.0, "far": 11.0, "min": 4.0, "ring": 3.0, "hard": true, "knock": true, "w": 3, "fx": "quake"}, {"anim": "roar", "special": "call", "wind": 1.1, "rec": 0.6, "far": 40.0, "w": 2}]},
	"reiss": {"who": "reiss", "name": "Captain Dragan Reiss", "title": "Breaker of Magdeburg", "boss": true, "hp": 1400, "post": 185, "speed": 5.2, "weapon": "wooden_handle_saber", "xp": 380, "idle": "stance", "size": 1.0, "rest": [0.25, 0.9], "parries": 0.22, "evades": 0.35,
		"phases": [[0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "light_1", "reach": 2.5, "arc": 110, "dmg": 17, "wind": 0.42, "rec": 0.12, "lunge": 1.9, "next": 1, "w": 4}, {"anim": "light_2", "reach": 2.5, "arc": 120, "dmg": 17, "wind": 0.65, "rec": 0.12, "lunge": 1.4, "next": 2, "w": 1}, {"anim": "light_3", "reach": 2.6, "arc": 120, "dmg": 24, "wind": 1.0, "rec": 0.8, "lunge": 1.8, "w": 1},
			{"anim": "thrust", "reach": 3.1, "arc": 40, "dmg": 28, "wind": 0.2, "rec": 0.7, "lunge": 4.2, "far": 6.0, "hard": true, "w": 3}, {"anim": "hook", "special": "shot", "dmg": 30, "wind": 0.35, "rec": 0.8, "aim": 0.6, "far": 30.0, "min": 4.0, "w": 3}, {"anim": "dash_attack", "reach": 2.7, "arc": 140, "dmg": 26, "wind": 0.6, "rec": 0.3, "lunge": 5.0, "far": 7.0, "next": 0, "w": 4}]},
	"krampus": {"who": "krampus", "name": "Krampus", "title": "The Horned Father", "boss": true, "hp": 2400, "post": 240, "speed": 4.4, "weapon": "chain_flail", "xp": 500, "idle": "boss_idle", "size": 1.12, "rest": [0.35, 1.0], "armor": true, "holds": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5, 6, 7]],
		"moves": [{"anim": "sweep", "reach": 4.2, "arc": 190, "dmg": 23, "wind": 0.95, "rec": 0.3, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 4.2, "arc": 190, "dmg": 23, "wind": 0.95, "rec": 0.3, "lunge": 1.4, "next": 2, "w": 1}, {"anim": "slam", "reach": 3.8, "arc": 80, "dmg": 33, "wind": 0.95, "rec": 1.0, "lunge": 1.8, "ring": 3.4, "hard": true, "knock": true, "w": 3, "fx": "quake"},
			{"anim": "hook", "special": "chain", "dmg": 10, "wind": 0.28, "rec": 0.35, "far": 16.0, "min": 5.0, "next": 2, "w": 5}, {"anim": "leap", "reach": 3.2, "arc": 360, "dmg": 31, "wind": 0.95, "rec": 0.8, "lunge": 11.0, "far": 13.0, "min": 4.0, "ring": 3.8, "hard": true, "knock": true, "w": 4, "fx": "quake"},
			{"anim": "charge", "special": "charge", "dmg": 29, "wind": 1.0, "rec": 0.8, "far": 22.0, "min": 5.0, "hard": true, "knock": true, "w": 4}, {"anim": "stomp", "special": "ice", "dmg": 24, "wind": 0.85, "rec": 0.6, "far": 30.0, "w": 4, "hard": true, "knock": true}, {"anim": "claw", "reach": 3.2, "arc": 150, "dmg": 21, "wind": 1.2, "rec": 0.15, "lunge": 3.0, "next": 0, "w": 5}]},
	"saint": {"who": "saint", "name": "Nikolaus", "title": "The Saint of Kaltental", "boss": true, "hp": 3000, "post": 260, "speed": 4.2, "weapon": "crozier", "xp": 0, "idle": "boss_idle", "size": 1.08, "rest": [0.35, 1.0], "armor": true, "holds": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5, 6]],
		"moves": [{"anim": "sweep", "reach": 3.9, "arc": 190, "dmg": 23, "wind": 0.95, "rec": 0.25, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.9, "arc": 190, "dmg": 23, "wind": 1.0, "rec": 0.6, "lunge": 1.4, "w": 1}, {"anim": "thrust", "reach": 4.3, "arc": 45, "dmg": 26, "wind": 0.2, "rec": 0.6, "lunge": 4.0, "far": 6.0, "w": 3},
			{"anim": "bless", "special": "light", "dmg": 21, "wind": 1.7, "rec": 0.5, "far": 40.0, "hard": true, "w": 5}, {"anim": "slam", "reach": 3.8, "arc": 360, "dmg": 31, "wind": 1.0, "rec": 0.9, "lunge": 1.4, "ring": 5.0, "hard": true, "knock": true, "w": 3, "fx": "holy"},
			{"anim": "roar", "special": "vanish", "wind": 1.6, "rec": 0.1, "far": 40.0, "w": 3}, {"anim": "bless", "special": "years", "dmg": 9, "wind": 1.5, "rec": 0.6, "far": 40.0, "hard": true, "w": 4}]},
	# The later chapters
	"soldier": {"who": "soldier", "base": "guard", "name": "Tilly's Soldier", "human": true},
	"musketeer": {"who": "soldier", "base": "marksman", "name": "Musketeer", "human": true},
	"gravekeeper": {"who": "sexton", "name": "Gravekeeper", "hp": 135, "post": 80, "speed": 3.5, "weapon": "scythe", "xp": 40, "idle": "stance", "size": 0.96, "rest": [0.7, 1.7], "guards": 0.3,
		"moves": [{"anim": "sweep", "reach": 3.2, "arc": 180, "dmg": 21, "wind": 0.9, "rec": 0.5, "lunge": 1.6, "next": 1, "w": 3}, {"anim": "backhand", "reach": 3.2, "arc": 180, "dmg": 21, "wind": 0.9, "rec": 0.8, "lunge": 1.2, "w": 1}, {"anim": "thrust", "reach": 3.4, "arc": 45, "dmg": 24, "wind": 0.24, "rec": 0.9, "lunge": 3.0, "far": 4.8, "hard": true, "w": 2}]},
	"carver": {"who": "carver", "name": "Sepp Holzer", "title": "The Man Who Carved Faces", "boss": true, "hp": 1050, "post": 180, "speed": 4.9, "weapon": "sickle", "xp": 320, "idle": "prowl", "size": 1.0, "rest": [0.3, 1.0], "armor": true, "calls": ["runner", "reaver"], "evades": 0.35,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "light_1", "reach": 2.4, "arc": 110, "dmg": 18, "wind": 0.46, "rec": 0.14, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "light_2", "reach": 2.4, "arc": 120, "dmg": 18, "wind": 0.7, "rec": 0.14, "lunge": 1.4, "next": 2, "w": 1}, {"anim": "light_3", "reach": 2.5, "arc": 120, "dmg": 24, "wind": 1.1, "rec": 0.7, "lunge": 1.8, "w": 1}, {"anim": "throw", "special": "knives", "dmg": 13, "wind": 0.9, "rec": 0.5, "far": 30.0, "min": 4.0, "w": 5}, {"anim": "bell", "special": "call", "wind": 0.9, "rec": 0.5, "far": 40.0, "w": 4}, {"anim": "leap", "reach": 2.8, "arc": 360, "dmg": 29, "wind": 1.05, "rec": 0.7, "lunge": 9.0, "far": 11.0, "min": 3.5, "ring": 2.8, "hard": true, "knock": true, "w": 5}]},
	"sexton_1": {"who": "sexton", "name": "The Elder Sexton", "title": "", "boss": true, "hp": 760, "post": 150, "speed": 3.7, "weapon": "scythe", "xp": 160, "idle": "boss_idle", "size": 1.06, "rest": [0.7, 1.7], "armor": true,
		"moves": [{"anim": "sweep", "reach": 3.6, "arc": 190, "dmg": 23, "wind": 0.95, "rec": 0.35, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.6, "arc": 190, "dmg": 23, "wind": 0.95, "rec": 0.8, "lunge": 1.4, "w": 1}, {"anim": "slam", "special": "rocks", "dmg": 24, "wind": 0.9, "rec": 0.8, "far": 34.0, "hard": true, "w": 3}, {"anim": "roar", "special": "vanish", "wind": 1.2, "rec": 0.3, "far": 40.0, "w": 3}]},
	"sexton_2": {"who": "sexton", "name": "The Younger Sexton", "title": "", "boss": true, "hp": 680, "post": 140, "speed": 5.0, "weapon": "great_hammer", "xp": 160, "idle": "boss_idle", "size": 0.95, "rest": [0.6, 1.5], "armor": true,
		"moves": [{"anim": "sweep", "reach": 3.1, "arc": 180, "dmg": 22, "wind": 1.0, "rec": 0.4, "lunge": 1.8, "w": 4}, {"anim": "slam", "reach": 3.1, "arc": 80, "dmg": 31, "wind": 0.95, "rec": 1.1, "lunge": 1.6, "ring": 2.9, "hard": true, "knock": true, "w": 3, "fx": "quake"}, {"anim": "charge", "special": "charge", "dmg": 27, "wind": 1.0, "rec": 0.9, "far": 20.0, "min": 5.0, "hard": true, "knock": true, "w": 4}]},
	"yourself": {"who": "matthias", "name": "The Man You Were", "title": "Magdeburg, 1631", "boss": true, "hp": 1500, "post": 190, "speed": 5.4, "weapon": "axe_1", "xp": 380, "idle": "stance", "size": 1.0, "rest": [0.2, 0.8], "parries": 0.24, "human": true, "evades": 0.35,
		"phases": [[0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5, 6]],
		"moves": [{"anim": "light_1", "reach": 2.4, "arc": 110, "dmg": 18, "wind": 0.44, "rec": 0.14, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "light_2", "reach": 2.4, "arc": 120, "dmg": 18, "wind": 0.7, "rec": 0.14, "lunge": 1.4, "next": 2, "w": 1}, {"anim": "light_3", "reach": 2.5, "arc": 120, "dmg": 25, "wind": 1.1, "rec": 0.7, "lunge": 1.8, "w": 1}, {"anim": "heavy", "reach": 2.6, "arc": 100, "dmg": 30, "wind": 0.5, "rec": 0.8, "lunge": 1.8, "hard": true, "w": 3}, {"anim": "dash_attack", "reach": 2.7, "arc": 130, "dmg": 25, "wind": 0.7, "rec": 0.3, "lunge": 5.0, "far": 7.5, "next": 0, "w": 4}, {"anim": "slam", "special": "ice", "dmg": 26, "wind": 0.95, "rec": 0.7, "far": 24.0, "hard": true, "knock": true, "w": 3}, {"anim": "roar", "special": "vanish", "wind": 1.5, "rec": 0.2, "far": 40.0, "w": 3}]},
	"ruprecht_1": {"who": "ruprecht", "name": "Knecht Ruprecht", "title": "The Other Servant", "boss": true, "hp": 1300, "post": 200, "speed": 4.4, "weapon": "bell_staff", "xp": 260, "idle": "boss_idle", "size": 1.04, "rest": [0.4, 1.1], "armor": true, "holds": true, "calls": ["runner"],
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "sweep", "reach": 3.9, "arc": 190, "dmg": 22, "wind": 0.95, "rec": 0.3, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.9, "arc": 190, "dmg": 22, "wind": 0.95, "rec": 0.7, "lunge": 1.4, "w": 1}, {"anim": "thrust", "reach": 4.2, "arc": 45, "dmg": 26, "wind": 0.22, "rec": 0.7, "lunge": 3.8, "far": 6.0, "w": 3}, {"anim": "hook", "special": "chain", "dmg": 10, "wind": 0.3, "rec": 0.4, "far": 15.0, "min": 5.0, "next": 0, "w": 4}, {"anim": "bell", "special": "call", "wind": 0.9, "rec": 0.4, "far": 40.0, "w": 3}, {"anim": "stomp", "special": "ice", "dmg": 25, "wind": 0.9, "rec": 0.6, "far": 28.0, "hard": true, "knock": true, "w": 4}]},
	"ruprecht": {"base": "ruprecht_1", "title": "Who Fills the Sack", "hp": 2100, "post": 230, "speed": 5.0, "xp": 480, "rest": [0.25, 0.9],
		"phases": [[0, 1, 2, 3, 5], [0, 1, 2, 3, 5, 6], [0, 1, 2, 3, 5, 6, 7]],
		"moves": [{"anim": "sweep", "reach": 3.9, "arc": 190, "dmg": 23, "wind": 1.0, "rec": 0.25, "lunge": 1.8, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.9, "arc": 190, "dmg": 23, "wind": 1.0, "rec": 0.5, "lunge": 1.4, "w": 1}, {"anim": "thrust", "reach": 4.2, "arc": 45, "dmg": 27, "wind": 0.22, "rec": 0.6, "lunge": 4.0, "far": 6.5, "w": 3}, {"anim": "hook", "special": "chain", "dmg": 10, "wind": 0.3, "rec": 0.35, "far": 16.0, "min": 5.0, "next": 0, "w": 4}, {"anim": "bell", "special": "call", "wind": 0.9, "rec": 0.4, "far": 40.0, "w": 0}, {"anim": "stomp", "special": "ice", "dmg": 26, "wind": 0.95, "rec": 0.6, "far": 28.0, "hard": true, "knock": true, "w": 4}, {"anim": "roar", "special": "vanish", "wind": 1.5, "rec": 0.15, "far": 40.0, "w": 4}, {"anim": "leap", "reach": 3.0, "arc": 360, "dmg": 31, "wind": 1.0, "rec": 0.8, "lunge": 10.0, "far": 12.0, "min": 4.0, "ring": 3.6, "hard": true, "knock": true, "w": 4, "fx": "ice"}]},
	"huntsman": {"who": "huntsman", "name": "The Huntsman", "title": "Who Keeps the List", "boss": true, "hp": 1450, "post": 200, "speed": 4.9, "weapon": "boar_spear", "xp": 360, "idle": "stance", "size": 1.0, "rest": [0.4, 1.1], "armor": true, "holds": true, "calls": ["runner"],
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "thrust", "reach": 3.9, "arc": 42, "dmg": 25, "wind": 0.26, "rec": 0.6, "lunge": 3.6, "far": 6.0, "w": 4}, {"anim": "sweep", "reach": 3.7, "arc": 180, "dmg": 22, "wind": 0.95, "rec": 0.35, "lunge": 1.8, "next": 2, "w": 4}, {"anim": "backhand", "reach": 3.7, "arc": 180, "dmg": 22, "wind": 0.95, "rec": 0.7, "lunge": 1.4, "w": 1},
			{"anim": "leap", "reach": 3.0, "arc": 360, "dmg": 30, "wind": 1.0, "rec": 0.9, "lunge": 9.0, "far": 11.0, "min": 4.0, "ring": 3.2, "hard": true, "knock": true, "w": 3}, {"anim": "bell", "special": "call", "wind": 0.9, "rec": 0.6, "far": 40.0, "w": 2}, {"anim": "charge", "special": "charge", "dmg": 28, "wind": 1.0, "rec": 0.9, "far": 22.0, "min": 5.0, "hard": true, "knock": true, "w": 4}]},
	"voss_masked": {"who": "voss_masked", "name": "Aldric Voss", "title": "Who Kept the Book", "boss": true, "hp": 1750, "post": 220, "speed": 4.0, "weapon": "crozier", "xp": 400, "idle": "boss_idle", "size": 1.0, "rest": [0.4, 1.1], "armor": true, "holds": true, "calls": ["runner", "reaver"],
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "sweep", "reach": 3.8, "arc": 190, "dmg": 24, "wind": 0.95, "rec": 0.3, "lunge": 1.9, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.8, "arc": 190, "dmg": 24, "wind": 0.95, "rec": 0.7, "lunge": 1.4, "w": 1}, {"anim": "bell", "special": "call", "wind": 1.0, "rec": 0.6, "far": 40.0, "w": 3},
			{"anim": "slam", "special": "rocks", "dmg": 25, "wind": 0.95, "rec": 0.8, "far": 34.0, "hard": true, "w": 4}, {"anim": "bless", "special": "years", "dmg": 9, "wind": 1.5, "rec": 0.6, "far": 40.0, "hard": true, "w": 3}, {"anim": "roar", "special": "vanish", "wind": 1.4, "rec": 0.2, "far": 40.0, "w": 3}]},
	"cellarer": {"who": "cellarer", "name": "The Cellarer", "title": "Who Lays the Table", "boss": true, "hp": 2300, "post": 250, "speed": 4.1, "weapon": "great_hammer", "xp": 460, "idle": "boss_idle", "size": 1.06, "rest": [0.4, 1.1], "armor": true, "holds": true, "calls": ["runner"],
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "sweep", "reach": 3.3, "arc": 180, "dmg": 26, "wind": 0.95, "rec": 0.3, "lunge": 1.9, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.3, "arc": 180, "dmg": 26, "wind": 0.95, "rec": 0.6, "lunge": 1.4, "w": 1}, {"anim": "slam", "reach": 3.3, "arc": 80, "dmg": 35, "wind": 0.95, "rec": 1.0, "lunge": 1.8, "ring": 3.2, "hard": true, "knock": true, "w": 3, "fx": "quake"},
			{"anim": "charge", "special": "charge", "dmg": 30, "wind": 1.0, "rec": 0.9, "far": 22.0, "min": 5.0, "hard": true, "knock": true, "w": 3}, {"anim": "bell", "special": "call", "wind": 1.0, "rec": 0.6, "far": 40.0, "w": 3}, {"anim": "throw", "special": "knives", "dmg": 14, "wind": 0.9, "rec": 0.5, "far": 30.0, "min": 4.0, "w": 4}]},
	"butcher": {"who": "butcher", "name": "The Butcher", "title": "Keeper of the First Barrel", "boss": true, "hp": 2300, "post": 260, "speed": 3.6, "weapon": "cleaver", "xp": 480, "idle": "boss_idle", "size": 1.12, "rest": [0.4, 1.1], "armor": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5, 6]],
		"moves": [{"anim": "sweep", "reach": 3.4, "arc": 180, "dmg": 27, "wind": 0.95, "rec": 0.3, "lunge": 2.0, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.4, "arc": 180, "dmg": 27, "wind": 0.95, "rec": 0.6, "lunge": 1.4, "w": 1}, {"anim": "slam", "reach": 3.4, "arc": 80, "dmg": 38, "wind": 0.95, "rec": 1.1, "lunge": 1.8, "ring": 3.3, "hard": true, "knock": true, "w": 3, "fx": "quake"}, {"anim": "charge", "special": "charge", "dmg": 32, "wind": 1.0, "rec": 0.9, "far": 24.0, "min": 5.0, "hard": true, "knock": true, "w": 5}, {"anim": "hook", "special": "chain", "dmg": 12, "wind": 0.28, "rec": 0.4, "far": 18.0, "min": 5.0, "next": 2, "w": 5}, {"anim": "grab", "reach": 2.7, "arc": 70, "dmg": 38, "wind": 0.75, "rec": 1.1, "lunge": 2.6, "hard": true, "knock": true, "w": 2}, {"anim": "stomp", "special": "rocks", "dmg": 26, "wind": 0.9, "rec": 0.7, "far": 40.0, "hard": true, "w": 4}]},
	"korbinian_masked": {"who": "korbinian_masked", "name": "Korbinian", "title": "Your Friend", "boss": true, "hp": 1900, "post": 230, "speed": 4.2, "weapon": "great_hammer", "xp": 420, "idle": "boss_idle", "size": 1.0, "rest": [0.35, 1.1], "armor": true, "holds": true,
		"phases": [[0, 1, 2, 3], [0, 1, 2, 3, 4], [0, 1, 2, 3, 4, 5]],
		"moves": [{"anim": "sweep", "reach": 3.1, "arc": 180, "dmg": 26, "wind": 1.0, "rec": 0.3, "lunge": 1.9, "next": 1, "w": 4}, {"anim": "backhand", "reach": 3.1, "arc": 180, "dmg": 26, "wind": 1.0, "rec": 0.6, "lunge": 1.4, "w": 1}, {"anim": "slam", "reach": 3.1, "arc": 80, "dmg": 36, "wind": 1.0, "rec": 1.0, "lunge": 1.8, "ring": 3.2, "hard": true, "knock": true, "w": 3, "fx": "quake"}, {"anim": "charge", "special": "charge", "dmg": 30, "wind": 1.05, "rec": 0.8, "far": 22.0, "min": 5.0, "hard": true, "knock": true, "w": 4}, {"anim": "leap", "reach": 3.0, "arc": 360, "dmg": 34, "wind": 0.95, "rec": 0.9, "lunge": 9.0, "far": 11.0, "min": 4.0, "ring": 3.4, "hard": true, "knock": true, "w": 4, "fx": "quake"}, {"anim": "bless", "special": "light", "dmg": 20, "wind": 1.6, "rec": 0.5, "far": 40.0, "hard": true, "w": 4}]},
}


static func foe(kind: String) -> Dictionary:
	var d: Dictionary = FOES[kind]
	if d.has("base"):
		var out: Dictionary = FOES[d.base].duplicate()
		out.merge(d, true)
		return out
	return d


static func cost(ability: String) -> float:
	return ABILITIES[ability].cost * (0.75 if Game.has("w6") else 1.0)


# ---- Difficulty: Story, Adventure, Hard ----

## How hard enemies hit.
static func hurt() -> float:
	return [0.58, 1.15, 1.45][Game.settings.difficulty] * (1.0 + [0.008, 0.014, 0.018][Game.settings.difficulty] * Game.state.mission)


## How much they can take. His axe grows sharper through the night, and so the common ones grow tougher.
static func tough(boss: bool) -> float:
	return [1.05, 1.4, 1.65][Game.settings.difficulty] if boss else [0.75, 1.15, 1.4][Game.settings.difficulty] * (1.0 + [0.02, 0.05, 0.06][Game.settings.difficulty] * Game.state.mission)


## How quickly their guard gives way.
static func crack() -> float:
	return [1.25, 0.94, 0.84][Game.settings.difficulty]


## Turns, as in God of War: there are always the same few attack tokens, and the difficulty sets what a turn costs.
## Whoever cannot pay walks round the player and waits.
const TOKENS := 2


## What it costs to attack: everything there is, so that they come one by one; on Hard two of the common ones may come together.
static func price(foe_data: Dictionary) -> int:
	return TOKENS if foe_data.get("armor", false) else [2, 2, 1][Game.settings.difficulty]


## How watchful they are: how readily they guard and slip away.
static func wary() -> float:
	return [0.35, 1.3, 1.7][Game.settings.difficulty]


## How often a blow is held back a moment to catch whoever answers too early.
static func feint() -> float:
	return [0.0, 0.24, 0.36][Game.settings.difficulty]


## Seconds between one attacker finishing and the next stepping in. A single enemy has nobody to wait for.
static func pause(crowd: int) -> float:
	return ([2.2, 1.05, 0.6] if crowd > 1 else [1.5, 0.5, 0.3])[Game.settings.difficulty]


## Rest between one enemy's own attacks.
static func calm() -> float:
	return [1.3, 0.85, 0.72][Game.settings.difficulty]


## How long a blow is announced: lower is slower.
static func slow() -> float:
	return [0.90, 1.05, 1.13][Game.settings.difficulty]


## Health that each kill gives back.
static func spoils() -> float:
	return [7.0, 0.0, 0.0][Game.settings.difficulty]
