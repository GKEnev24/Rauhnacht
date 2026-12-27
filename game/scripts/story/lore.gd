class_name Lore
## The quest log, keepsakes, lost names, the lines on the death screen, and the credits.

# One for each mission: what is to be done, and how it is remembered afterwards
const QUESTS := [
	["Christmas Eve at the farm. Cut the wood, and bring Liesl in from the cold.", "Something with horns came to the farm. It took Liesl from her bed."],
	["Go down to Kaltental and find someone who knows what took her.", "The village mourns one child a year and calls it winter. Father Benedikt spoke of three bells that bind the beast."],
	["Follow the Bell Road into the forest and ring the first bell.", "The first bell rang. The goat that guarded it wore a chain round its neck."],
	["Meet Korbinian at the old mine and bring back silver.", "The thing at the bottom of the mine was Marta Stahl, the smith's wife. The masks are people."],
	["Krampus is hunting you, and you have no axe. Run.", "He caught you on the ice, and gave you back your axe."],
	["Find the man who carves the masks.", "Sepp Holzer had carved a mask for you as well. It is dated 1641."],
	["Put on the mask and walk among them.", "In one hour the mask took your daughter's name. You took it off again."],
	["Ring the bell in the drowned church.", "Frau Perchta had two faces, and she showed you both. The second bell rang."],
	["Old Veit wants to show you a grave in the Crow Field.", "The grave is yours. The lid of the coffin is scratched from the inside."],
	["There is smoke over Kaltental. Go back.", "Voss kept a ledger: a child each year, for bread. Your Liesl is the first name in it."],
	["The Beaked Ones have come for the bread. Get your neighbours to the church, and be quiet.", "The Long Beak was Walburga, Hanne's mother. She held the lamp the night Liesl's name was written."],
	["Drink what Hanne gives you, and remember Magdeburg.", "You held the cathedral door shut. You opened another one, and Agnes stood behind it."],
	["Anni is gone. Follow her thread to the old salt workings.", "Knecht Ruprecht fills the sack. Krampus got there first, and gave Anni back."],
	["The Wild Hunt rides on the high moor. Go to it before it comes to you.", "The Huntsman struck your name off his list. Somebody has paid seven winters for Liesl."],
	["Climb to the white fortress and ring the last bell.", "The third bell rang, and the mountain came down."],
	["Go into the ice and kill Krampus.", "He was hiding the children, not eating them. The kind old priest was the one to fear."],
	["You are eight years old, and something with horns has you by the hand.", "Krampus made soup, and learned your name. He dug Papa out of the snow because you asked him to."],
	["Follow the seven children down the mountain and keep them alive.", "Under Ruprecht's mask was Jost, the son Krampus had been looking for."],
	["They are coming for Kaltental. Hold the square.", "The village burned, and it held."],
	["Agnes left something under the stove. Go home.", "Seven winters, one candle for each. She bought them with her own years, and never said."],
	["Something lies under the church. Go down.", "The miracle of the three children was a lie. His ring was buried with them."],
	["Lead your neighbours up the pilgrim road to the abbey.", "They put a mask on Korbinian. You broke the mask and not the man."],
	["Everyone who ever signed is still sitting at his table. Get past them.", "You blew the horn, and the Hunt took its own. The table is empty."],
	["Go in, and end it.", "It is over."],
]

# Kept things: the mission after which it is carried, name, what it is
const KEEPSAKES := [
	[1, "Birch rod", "It lay on Liesl's pillow. That is what he leaves the wicked ones.", "rod"],
	[3, "Broken chain", "From the neck of the Habergeiss. Somebody had chained it there.", "broken"],
	[4, "Marta's mask", "Limewood, cut green, boiled in linseed. There is a strap at the back.", "marta"],
	[6, "Mask of a father", "Father of Liesl. Reaver. 1641. It would fit you.", "father"],
	[9, "Half a page", "Received of M. Rauch, being dead. Whatever first. The rest is burnt.", "half"],
	[10, "The ledger", "Every winter, one name. The first of them is Liesl's.", "ledger"],
	[11, "The Long Beak's shears", "A midwife's knot in the thread round the handle. She cut every cord in Kaltental.", "beak"],
	[14, "The Huntsman's horn", "Blow it once, when a door has shut behind you and there are people sitting who ought to be lying down.", "hunthorn"],
	[20, "Seven candle ends", "A winter scratched into each. The last one is hardly burnt.", "candles"],
	[21, "The bishop's ring", "It was buried with the three children. It is the part of him that is sorry.", "bishop"],
]

# name, line, x, z
const NAMES := [
	["Lukas Brandt, 7", "A wooden top, still painted. He was promised in 1642 for eleven sacks of rye.", 60.0, 297.0],
	["Anna Moser, 9", "A blue ribbon tied round a nail. Her brother still sets a place for her.", -62.0, 306.0],
	["Peter Lang, 6", "A tin soldier with no head. He told everyone the captain was only sleeping.", 74.0, 561.0],
	["Resi Falk, 10", "A comb with four teeth. She used to braid the horses.", -300.0, 25.0],
	["Tobias Ull, 5", "One mitten. The other one came home.", 300.0, 215.0],
	["Marie Kranz, 11", "A page of sums, every one of them right.", 520.0, 126.0],
	["Hansl Reiter, 8", "A whistle cut from willow. It still plays one note.", 170.0, -84.0],
	["Klara Wirt, 7", "A doll with a new dress. Ottilie sewed it, and will not say when.", -230.0, -154.0],
	["Georg Thal, 9", "A stone with a hole in it, for luck.", -120.0, 526.0],
	["Vroni Stahl, 6", "A horseshoe nail bent into a ring. The smith's work. The smith's daughter.", 351.0, 27.0],
	["Simon Veit, 8", "A boy's spade, no longer than an arm. It is the only grave the old man never dug.", -262.0, 164.0],
	["Elsbeth Gruber, 4", "A bootlace knotted eleven times. Hanne was teaching her to count.", -432.0, 452.0],
]

## Wayside crosses, as they stand beside mountain roads wherever somebody died: for whom, what is written, x, z, facing.
const CROSSES := [
	["Jakob Ull, carter", "He sat down here to rest. Traveller, do not rest. 6 December 1639.", -0.2, 461.2, -1.18],
	["Barbara Lang, 8", "She ran ahead to meet the good bishop. Her shoes stood here, filled with nuts. 5 December 1598.", -77.3, 243.2, -0.55],
	["Veit Kranz, shepherd", "A stranger with a sack asked him the way, and he showed it. 5 December 1611.", -342.9, 111.5, -0.45],
	["Three burners", "They heard a church bell where there is no church. 5 December 1574.", -347.4, -138.6, -0.97],
	["Elias Moser, baker", "He would not give a name. 6 December 1643.", 56.3, 214.1, -2.09],
	["The miller's wife", "She followed her son's voice up the stream. He was nine years dead. 5 December 1622.", 87.6, -225.0, -1.91],
	["Caspar, pedlar", "He had turned back. They found him facing the other way. 5 December 1633.", 256.3, -402.1, -2.57],
	["Brother Anselm", "He left the abbey by night with a book under his coat. The book was not found. 6 December 1587.", 53.8, -525.4, -0.67],
	["A child, unnamed", "The horned one sat beside it until morning, to keep off the wolves. Nobody believed the finder. 1603.", -122.7, -278.0, -2.95],
	["Fourteen pilgrims", "The abbot wrote that it was the cold. 6 December 1529.", -229.1, 429.4, -0.07],
	["Rosina Gruber, 5", "She asked me why he always smiles. I had no answer. 5 December 1619.", 428.0, 275.6, -2.28],
	["The oldest one", "The paint is gone. Under it is one date, cut again and again, as deep as the wood goes. The fifth of December.", 581.6, 76.1, -1.99],
]

const DEATHS := [
	"A red flash means it cannot be parried. Move.",
	"Break their guard and the axe will do the rest.",
	"A flask is worth more before you need it.",
	"Parry late, not early.",
	"Walk softly. A blow from behind ends the fight before it begins.",
	"Dodge through a blow as it falls, then strike at once.",
	"Flick the mouse or the stick sideways to watch another enemy.",
	"The bells raise the dead. Silence the bellringer first.",
	"Silver is hidden all over the valley. The axe is hungry.",
	"Spend your skill points. You will not need them in the grave.",
	"Shields stop light blows. Charge a heavy one.",
]

const CREDITS := [
	["t", "Rauhnacht", 120],
	["p", "A Christmas story for the longest night", 28],
	["h", "Game, story, characters, world and code", 26], ["p", "GKEnev24 with Claude", 34],
	["h", "Built with", 26], ["p", "Godot Engine and Blender", 30],
	["h", "Bodies, faces and clothes", 26], ["p", "MakeHuman and MPFB2, with clothes, hair and horns by\nculturalibre, Donitz, Elvaerwyn, grinsegold, MaciekG, MargaretToigo, Mika Suominen, Mindfront, punkduck, RehmanPolanski, sohh.\nCC-BY 4.0 and CC0, changed for this game. The full list is in THIRD_PARTY.md beside the source code", 26],
	["h", "The horse and her saddle", 26], ["p", "after Armored Horse by naminoff on Sketchfab, CC-BY 4.0, changed", 28],
	["h", "The dog", 26], ["p", "after Dog rigged by Nyilonelycompany on Sketchfab, CC-BY 4.0, changed", 28],
	["h", "Scanned props and surfaces", 26], ["p", "Poly Haven and ambientCG", 30],
	["h", "Movement", 26], ["p", "Quaternius, Universal Animation Library, reworked and extended", 28],
	["h", "Voices", 26], ["p", "Qwen3-TTS, one designed voice for each character", 28],
	["h", "Lettering", 26], ["p", "EB Garamond, Cormorant SC, UnifrakturCook", 28],
	["h", "For", 26], ["p", "everyone who was told to be good, or else", 32],
	["t", "Frohe Weihnachten", 80],
]
