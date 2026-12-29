class_name Folk
extends Node3D
## The people outside the valley, and what they ask for. They live where their village stands, and only while it does.
## A task is a row of steps; Game.state.tasks remembers how far it has come (-1 when it is done).

## who: [village in wide.json, metres from its fire, angle, pose, whose voice, whose body]
const PEOPLE := {
	"kunz": [0, 2.6, 0.4, "arms_folded"], "rosa": [1, 2.7, 0.2, "idle"], "lorenz": [1, 3.4, 2.4, "idle"], "gretl": [2, 2.2, 1.0, "lean"],
	"ambros": [3, 2.8, 0.8, "pray"], "barbara": [5, 2.6, 0.3, "idle"], "dorn": [6, 2.4, 1.2, "arms_folded"], "ilse": [7, 2.7, 2.5, "idle"],
	"matz": [8, 2.8, 1.5, "arms_folded"], "traudl": [9, 2.6, 0.9, "idle"], "urban": [11, 2.5, 0.6, "lean"], "zenta": [12, 2.6, 1.1, "arms_folded"],
	"severin": [14, 3.0, 0.7, "sit"], "franzi": [15, 2.4, 0.4, "crouch"], "jakob": [16, 2.5, 0.8, "lean"],
	"burgher": [1, 3.2, 1.3, "arms_folded"], "granny": [1, 3.0, 5.2, "idle"], "maid": [8, 3.0, 0.3, "idle"], "youth": [0, 3.2, 5.2, "lean"],
	# Neighbours with a worry: their voice and their body are of the common sort
	"theres": [2, 3.0, 3.2, "arms_folded", "woman_1", "wife_b"], "florian": [3, 3.0, 3.4, "idle", "youth", "youth"], "afra": [5, 3.0, 5.4, "idle", "maid", "maid"],
	"ruf": [6, 3.0, 4.0, "lean", "man_1", "farmer_b"], "balthes": [7, 3.2, 5.4, "arms_folded", "burgher", "burgher"], "wendel": [9, 3.0, 4.6, "idle", "man_2", "man_2"],
	"notburga": [11, 3.0, 4.7, "idle", "granny", "granny"], "leonhard": [12, 3.0, 5.0, "idle", "man_1", "farmer_a"], "regina": [15, 3.0, 5.4, "idle", "woman_1", "wife_a"], "kilian": [10, 3.0, 1.0, "arms_folded", "man_1", "farmer_b"],
	"emmeram": [16, 3.0, 3.6, "arms_folded", "man_2", "man_2"],
	# Kaltental's own, whom the story moves: where they stand on most days
	"man_1": [Town.KALTENTAL, -3.6, 309.6], "man_2": [Town.KALTENTAL, -3.4, 302.6], "woman_1": [Town.KALTENTAL, 3.6, 302.8],
}
## They let him come to them.
const STAY := {"severin": true, "ambros": true, "franzi": true, "dorn": true, "gretl": true, "man_1": true, "man_2": true, "woman_1": true}
## Neighbours without a task of their own: [village, metres, angle, pose]
const CROWD := [
	["farmer_a", 0, 3.4, 2.6, "idle"], ["wife_a", 0, 3.2, 4.0, "talk"], ["farmer_b", 1, 6.0, 3.6, "idle"], ["wife_b", 1, 6.4, 4.0, "talk"], ["wife_a", 5, 3.4, 2.6, "idle"],
	["farmer_b", 5, 3.6, 4.2, "sit"], ["farmer_a", 7, 3.2, 2.8, "sit"], ["wife_b", 7, 3.4, 4.1, "idle"], ["farmer_b", 8, 3.6, 3.4, "idle"], ["wife_a", 8, 3.5, 4.6, "talk"],
	["farmer_a", 9, 3.2, 3.0, "kneel_work"], ["farmer_b", 11, 3.0, 3.2, "sit"], ["wife_b", 12, 3.2, 3.4, "idle"], ["farmer_a", 15, 3.6, 3.0, "talk"], ["wife_b", 15, 3.4, 4.2, "idle"],
]
## What each of them works at: [what it stands on, its size, turned by, [thing, across, towards the fire, size, lying, from how high it is set down]].
const STANDS := {
	"tools": ["WoodenTable_01", 0.9, 0.0, [["cross_pein_hammer", -0.55, 0.10, 1.0, true], ["handsaw_wood", -0.10, -0.08, 1.0, true], ["wooden_hammer_01", 0.30, 0.12, 1.0, true], ["wooden_axe", 0.50, -0.02, 1.0, true]]],
	"kitchen": ["round_wooden_table_01", 0.82, 0.0, [["wooden_cutting_board", 0.18, 0.22, 1.0, false], ["yellow_onion", 0.10, 0.22, 1.0, false], ["yellow_onion", 0.26, 0.20, 0.9, false], ["wooden_bowl_01", -0.28, 0.16, 1.0, false], ["food_apple_01", -0.10, -0.06, 0.9, false], ["food_apple_01", -0.02, -0.14, 1.0, false], ["wooden_spoon", -0.06, 0.36, 1.0, false], ["jug_01", 0.18, -0.26, 0.9, false], ["wooden_candlestick", -0.28, -0.20, 1.0, false]]],
	"arms": ["WoodenTable_01", 0.9, 0.0, [["ornate_medieval_mace", 0.05, -0.05, 0.9, true], ["wooden_handle_saber", -0.35, 0.14, 0.9, true], ["ornate_war_hammer", 0.42, 0.12, 0.9, true]]],
	"still": ["wooden_bookshelf_worn", 0.8, 0.0, [["brass_pot_02", -0.30, 0.02, 0.8, false, 1.05], ["jug_01", 0.02, 0.02, 0.8, false, 1.05], ["wicker_basket_02", 0.30, 0.02, 0.8, false, 1.05], ["wooden_bowl_02", -0.32, 0.02, 1.0, false, 0.62], ["wooden_bowl_02", -0.12, 0.04, 1.0, false, 0.62], ["brass_goblets", 0.25, 0.02, 0.7, false, 0.62]]],
	"books": ["WoodenTable_01", 0.9, 0.0, [["book_encyclopedia_set_01", -0.50, -0.06, 0.9, false], ["wooden_candlestick", 0.35, -0.08, 1.0, false], ["wooden_bowl_02", 0.55, 0.12, 1.0, false]]],
	"chair": ["WoodenChair_01", 0.85, 0.0, []],
}
const WORK := {"kunz": "tools", "rosa": "kitchen", "lorenz": "arms", "ambros": "books", "barbara": "still", "dorn": "chair", "ilse": "kitchen", "matz": "tools", "traudl": "tools", "severin": "kitchen", "jakob": "tools"}
## Steps: {"at": [road, how far along it, metres beside it], "foes" or "do", "thing"}, {"bring": kind of goods or "ore", "n"}, {"to": who}.
## "next" is what the quest log says while the step lasts, "say" what is said when it is finished.
const TASKS := [
	{"id": "mill", "who": "kunz", "name": "The Mill at Night", "hail": ["kunz", "You there, with the axe! Have you a moment for a miller?"], "pay": 12, "xp": 90,
		"ask": [["kunz", "You have an axe. Good. My wheel turns at night, Rauch, and there is no water in the race. It froze on Saint Barbara's day."], ["kunz", "My boy went down to look. That was three nights ago. Something is being ground down there, and it is not corn.", "fear"]],
		"steps": [
			{"at": [5, 0.22, 16.0], "foes": ["runner", "ringer", "reaver"], "next": "Go down to Kunz's mill beside the road to Salzbrück"},
			{"at": [5, 0.22, 16.0], "do": "Look between the millstones", "thing": "ruin", "next": "Look into the mill", "say": [["matthias", "Bronze. They were grinding church bells to dust, so that nobody could ring them again."]]},
			{"to": "kunz", "next": "Tell Kunz what was in the mill", "say": [["kunz", "And my boy? Say it. I have been saying it to myself for three days.", "grief"], ["matthias", "His shoes are gone from the door, and so is the bread. He walked away from there, Kunz. On his own feet."], ["kunz", "Then I will leave a lantern in the window. Until he sees it. However long that is.", "warm"]]}],
		"late": ["kunz", "The lantern is lit. He always was slow, that boy."]},
	{"id": "goose", "who": "rosa", "name": "A Goose for Sixty", "hail": ["rosa", "You look like somebody who knows where meat comes from. Come here a moment."], "pay": 15, "xp": 60,
		"ask": [["rosa", "Sixty people are sleeping in my house tonight, and not one of them is paying. I promised them goose for Christmas."], ["rosa", "There is no goose. There has been no goose since the Swedes. Bring me meat, and I will lie about the rest."]],
		"steps": [{"bring": "meat", "n": 3, "next": "Bring Rosa three pieces of game", "say": [["rosa", "They said grace over it. Sixty people, and you could have heard the snow. Nobody has asked what it was."], ["matthias", "What will you tell them if they do?"], ["rosa", "Goose. I am an innkeeper, not a saint.", "warm"]]}],
		"late": ["rosa", "Upstairs they are singing. Badly. I would not have it stop for all the salt in Salzbrück."]},
	{"id": "salt", "who": "lorenz", "name": "Forty Pounds of Salt", "hail": ["lorenz", "A word, sir. Quietly, if you please."], "pay": 21, "xp": 120,
		"ask": [["lorenz", "I sell steel to anyone who comes home from the war with coins and no manners. But salt is my trade, and one cart of it is missing."], ["lorenz", "It left for the abbey a week ago. The horse came back alone. It had bells plaited into its mane.", "fear"]],
		"steps": [
			{"at": [7, 0.55, 13.0], "foes": ["reaver", "marksman", "shield"], "next": "Find the salt cart on the road to Sankt Kolman"},
			{"at": [7, 0.55, 13.0], "do": "Open the carter's box", "thing": "cart", "next": "Look at what the cart carried", "say": [["matthias", "There is no salt in this. There are masks. Forty of them, and every one is made for a child."]]},
			{"to": "lorenz", "next": "Tell Lorenz what his cart carried", "say": [["matthias", "It was never salt."], ["lorenz", "He paid in old silver. A bishop's head on every coin. I thought, a pious man, why look under the lid?", "fear"], ["matthias", "Next time, look."], ["lorenz", "I burned the rest of his order. I kept nothing. Take this, it is his money, and I cannot sleep in the same house with it."]]}],
		"late": ["lorenz", "I weigh every sack myself now. And I look under every lid."]},
	{"id": "light", "who": "gretl", "name": "The Light on the Moor", "hail": ["gretl", "Young man! Your eyes are good. Come and look at something for me."], "pay": 5, "xp": 90,
		"ask": [["gretl", "Do you see it? No, you are looking at the moon. Lower. By the lake. It has been there every Christmas Eve for forty years."], ["gretl", "My husband went out that way to fetch the midwife, and never came back. They told me he had run off. With the miller's sister, they said."], ["gretl", "I am too old to walk over there. And I think I have been afraid of what I would find. Go and look for me.", "grief"]],
		"steps": [
			{"at": [22, 0.62, 30.0], "do": "Look at the light in the ice", "thing": "lantern", "next": "Follow the light on the road between Moosheim and Wolfsgrund", "say": [["matthias", "A lantern, frozen in. There is a hand round the handle. He was going the right way. He was nearly there."]]},
			{"to": "gretl", "next": "Tell Gretl what the light was", "say": [["matthias", "He did not run off, Gretl. He went through the ice. He was carrying the lantern, and the road to the midwife was right in front of him."], ["gretl", "Forty years I have cursed that man at every meal. Oh, my dear. Oh, you good, stupid man.", "grief"], ["gretl", "Is it not dreadful? I have not been this happy since the wedding.", "warm"]]}],
		"late": ["gretl", "It did not burn last night. He knows that I know."]},
	{"id": "page", "who": "ambros", "name": "The Unwritten Dead", "hail": ["ambros", "Forgive me. You have been to places where I cannot go. May I ask you something?"], "pay": 11, "xp": 120,
		"ask": [["ambros", "I keep the book of the dead for eleven parishes. Every name, every day. It is a quiet office."], ["ambros", "In the book from Grenzfeld there are names in a hand that is not mine. The village burned in November. The names were written in October.", "fear"], ["ambros", "The church chest is still there, under the ashes. I must know who wrote in it."]],
		"steps": [
			{"at": [8, 0.94, 14.0], "foes": ["reaver", "ringer", "runner", "runner"], "next": "Go to the burnt village of Grenzfeld"},
			{"at": [8, 0.94, 14.0], "do": "Open the church chest", "thing": "treasure_chest", "next": "Find the church chest of Grenzfeld", "say": [["matthias", "Every house, name by name. The whole village. And at the bottom one more line, with tonight's date. It has not been filled in."]]},
			{"to": "ambros", "next": "Bring the book to Ambros at Sankt Kolman", "say": [["ambros", "It is a beautiful hand. An old hand. Nobody has made that letter so for three hundred years."], ["matthias", "Then burn it."], ["ambros", "No. I will fill in the last line myself, with the name of the one who wrote it. Let us see how he likes to be expected.", "anger"]]}],
		"late": ["ambros", "The page has begun to smoke at the edges. I find that encouraging."]},
	{"id": "frost", "who": "barbara", "name": "Black Fingers", "hail": ["barbara", "Stop. Show me your fingers. And then I have something to ask of you."], "pay": 12, "xp": 60,
		"ask": [["barbara", "Sit, and take your gloves off. All ten? Good. Eleven people came in this week, and I could not count to ten on any of them."], ["barbara", "Hot water does nothing for it. Fish oil does. Bring me fish, and do not tell me about the smell."]],
		"steps": [{"bring": "fish", "n": 3, "next": "Bring Barbara three fish", "say": [["barbara", "Good. The liver is what I want. You may have the opinion of the rest of it."], ["barbara", "The girl by the window will keep her hand. She plays the fiddle. I thought you would like to know what you did today.", "warm"]]}],
		"late": ["barbara", "Listen. That is her, upstairs. She only knows the one carol."]},
	{"id": "peace", "who": "dorn", "name": "The War Is Over", "hail": ["dorn", "Halt! Who goes there? Speak, or be shot at!"], "pay": 18, "xp": 120,
		"ask": [["dorn", "Halt. Whose are you? The Emperor's? Then come to the fire. We have held this place for two years, and nobody has relieved us.", "anger"], ["matthias", "Captain, the war is over. They signed the peace in October."], ["dorn", "That is what the last one said. He was a spy. I would need to see it written, and sealed. I have my orders."]],
		"steps": [
			{"to": "lorenz", "next": "Ask Lorenz in Salzbrück for a printed copy of the peace", "say": [["matthias", "I need the peace. The one they printed."], ["lorenz", "It was nailed to the salt office. Take it. Nobody reads it any more. People looked at it for a day, and then they went to look for bread."]]},
			{"to": "dorn", "next": "Bring the peace to Captain Dorn in Hohenwart", "say": [["dorn", "The twenty-fourth of October. It is the right seal."], ["dorn", "I hanged two men for desertion in November. They said they were going home for Christmas. They said it was over.", "grief"], ["matthias", "What were their names?"], ["dorn", "Paul Riedl. Hannes Vogt. I will take them home myself. Open the gate. All of you, go home. That is an order."]]}],
		"late": ["dorn", "The gate is open. It is a strange thing to look at, an open gate."]},
	{"id": "letter", "who": "ilse", "name": "The Longest Road", "hail": ["ilse", "Are you travelling far? I hope so. I have waited two years for somebody who is."], "pay": 27, "xp": 220, "point": true,
		"ask": [["ilse", "There is a letter behind my bar. It has been there longer than I have. For Severin, at the farm they call Am Ende."], ["ilse", "That is the other end of the world. Thirty kilometres, over every pass there is. No carter will take it, and I cannot throw it in the stove."]],
		"steps": [{"to": "severin", "next": "Carry the letter to Severin at Am Ende, the last farm in the north", "say": [["severin", "Sit down. The place is laid. It is laid every Christmas Eve, for whoever comes. Nobody has come yet, but the soup is good."], ["matthias", "I have a letter for you. From the south."], ["severin", "Read it to me. My eyes are only good for snow now."], ["matthias", "Dear father. The war cannot last another winter. Keep my place at the table. I am coming home. It is dated seven years ago.", "grief"], ["severin", "Seven years. Well. It is a long road, and he never could pass an inn.", "grief"], ["severin", "Then the place stays laid. But tonight you sit in it. Eat. Somebody ought to.", "warm"]]}],
		"late": ["ilse", "You carried it all that way? Then the next one who drinks here drinks on Severin."]},
	{"id": "bell", "who": "matz", "name": "A Voice for the Bell", "hail": ["matz", "Come here! No, closer! I want you to hit something for me!"], "pay": 9, "xp": 100,
		"ask": [["matz", "Knock on it. Go on. You hear that? Dead. I cast it from soldiers' buckles and a cannon, and it sounds like soldiers' buckles and a cannon."], ["matz", "It wants silver. Not much. Silver is what lets a bell sing. And there are things in these woods that cannot bear to hear it."]],
		"steps": [{"bring": "ore", "n": 6, "next": "Bring Matz six pieces of silver ore", "say": [["matz", "Stand back, and cover your ears. No. Do not cover them. Listen."], ["matz", "There. It was a cannon at Nördlingen. It killed I do not know how many. Now it will call them in to supper.", "warm"]]}],
		"late": ["matz", "They heard it as far as Karfels last night. And something in the wood heard it, too, and went the other way."]},
	{"id": "knock", "who": "traudl", "name": "Three Knocks", "hail": ["traudl", "Stand still. Do you hear that, under your boots?"], "pay": 20, "xp": 130,
		"ask": [["traudl", "Put your ear to the rock. Three knocks, and then a pause. That is how a miner says: I am alive, dig here."], ["traudl", "All my people are up here. I have counted them twice.", "fear"], ["traudl", "There is an old air shaft beside the Windisch road. The knocking is loudest there."]],
		"steps": [
			{"at": [15, 0.24, 15.0], "foes": ["brute", "runner", "runner"], "next": "Go to the old air shaft on the road to Windisch"},
			{"at": [15, 0.24, 15.0], "do": "Listen at the shaft", "thing": "mine_frame", "next": "Listen at the air shaft", "say": [["matthias", "It is not coming from the rock. There is a wall across the shaft, made of brick. Somebody closed it from this side."]]},
			{"to": "traudl", "next": "Tell Traudl about the wall", "say": [["traudl", "A wall. My grandmother told me about a wall. There was a sickness in the lower gallery, in the plague year, and they closed it."], ["matthias", "With the shift still inside."], ["traudl", "She said they knocked for nine days. We will open it tomorrow, and carry them out, and say every name. Then perhaps it will be quiet.", "grief"]]}],
		"late": ["traudl", "Twenty-two of them. They were sitting in a row, holding hands. It is quiet now."]},
	{"id": "sheep", "who": "urban", "name": "Nineteen Sheep", "hail": ["urban", "Have you met any sheep on the road? Nineteen of them?"], "pay": 11, "xp": 90,
		"ask": [["urban", "Nineteen. I had nineteen when it got dark, and in the morning I had none. No blood, no wolf. The gate was shut."], ["urban", "They went north, all in one line. Sheep do not walk in a line. I would go myself, but I have this leg, and I am afraid."]],
		"steps": [
			{"at": [17, 0.45, 18.0], "do": "Look at the ring in the snow", "thing": "effigy", "next": "Follow the tracks beside the road to Gletschertor", "say": [["matthias", "They stood in a ring here all night, close together, facing outward. And in the middle, where it is dry, somebody small was sleeping."]]},
			{"at": [17, 0.52, -16.0], "foes": ["runner", "runner", "runner", "reaver"], "next": "Drive off what the sheep were standing against"},
			{"to": "urban", "next": "Tell Urban about his sheep", "say": [["matthias", "They kept somebody warm. A child. They stood round it until morning, and then they walked on with it."], ["urban", "Sheep do not do that."], ["matthias", "These did."], ["urban", "Then I do not want them back. Not before spring. Let them see it home.", "warm"]]}],
		"late": ["urban", "Seven came back this morning. One of them had a red thread round its neck, tied in a bow."]},
	{"id": "guides", "who": "zenta", "name": "Six Ropes", "hail": ["zenta", "Which way did you come? Over the ice? Then I need to talk to you."], "pay": 24, "xp": 150,
		"ask": [["zenta", "There were seven guides in Gletschertor. We take people over the ice. Now there are six ropes on the wall, and I am the seventh guide.", "grief"], ["zenta", "Something sits above the road to Karfels and calls down in our voices. It knows all our names. It called mine last night."]],
		"steps": [
			{"at": [16, 0.5, 17.0], "foes": ["brute", "ringer", "marksman", "reaver"], "next": "Find what calls on the road between Karfels and Gletschertor"},
			{"at": [16, 0.5, 17.0], "do": "Cut down the ropes", "thing": "cage", "next": "Cut down the guides' ropes", "say": [["matthias", "Six badges, six knots. It wore them round its neck, and it had left room for one more."]]},
			{"to": "zenta", "next": "Bring the badges to Zenta", "say": [["zenta", "Lenz. Big Toni. Little Toni. The Huber brothers. And Vroni. She taught me the knots."], ["zenta", "I will hang them by the door. Whoever wants to be a guide here must learn their names first, and only then the knots."]]}],
		"late": ["zenta", "Two girls from the village came to ask about the ropes. I told them the names. They came back the next day."]},
	{"id": "horse", "who": "franzi", "name": "One Word", "hail": ["franzi", "Mister! Mister! Are you brave, or do you only look it?"], "pay": 4, "xp": 90, "gift": ["gingerbread", 3],
		"ask": [["franzi", "My brother is under the table. He came back from the masked people, but he does not talk. I do it for him. He says good evening."], ["franzi", "He had a wooden horse. I carved the ears. They took it. If he had the horse, I think he would come out.", "grief"]],
		"steps": [
			{"at": [20, 0.3, 14.0], "foes": ["runner", "runner", "shield"], "next": "Look for the masked ones on the road to Sankt Kolman"},
			{"at": [20, 0.3, 14.0], "do": "Pick up the wooden horse", "thing": "horse", "next": "Find the wooden horse", "say": [["matthias", "One ear is longer than the other. This is it."]]},
			{"to": "franzi", "next": "Bring the horse to Franzi in Lindtal", "say": [["franzi", "You found it! Wait here. Wait. I have to go under the table."], ["franzi", "He took it. And he said a word. He said, horse. Mama is crying now, but it is the good kind.", "warm"], ["franzi", "This is for you. We baked them for Christmas. He says, thank you. No, he really said it."]]}],
		"late": ["franzi", "He said four words today. One of them was my name."]},
	{"id": "wolves", "who": "jakob", "name": "Winter Coats", "hail": ["jakob", "You move like a hunter. Have you got some time for an old one?"], "pay": 14, "xp": 70,
		"ask": [["jakob", "There are nine children in Wolfsgrund, and four coats. They go out in turns."], ["jakob", "I was a good shot, before my hands began to shake. I still have bolts to sell, and I still know what a hide is good for. Bring me four of them, hide or fur."]],
		"steps": [{"bring": "pelt", "n": 4, "next": "Bring Jakob four hides or furs", "say": [["jakob", "The smallest one asked me whether it was from Saint Nicholas. I said, no. From a man with an axe."], ["matthias", "What did he say?"], ["jakob", "He said, good. He said Nicholas frightens him. Strange child.", "fear"]]}],
		"late": ["jakob", "All nine of them are out there, throwing snow. Listen to that. I had forgotten the noise."]},
	{"id": "ring", "who": "maid", "name": "Married on Thursday", "hail": ["maid", "Please, wait. You came by the road, did you not? Did you see a man in a green hat?"], "pay": 14, "xp": 110,
		"ask": [["maid", "Andreas went to Karfels to fetch the ring. We are to be married on Thursday. He should have been back on Sunday.", "fear"], ["maid", "My mother says that he has thought better of it. He has not. He sold his boots for that ring."]],
		"steps": [
			{"at": [14, 0.42, 15.0], "foes": ["reaver", "runner", "runner"], "next": "Look for Andreas on the road to Karfels"},
			{"at": [14, 0.42, 15.0], "do": "Look into the cage", "thing": "cage", "next": "Look into the cage beside the road", "say": [["matthias", "It is empty, and the lock is broken from the inside. A green hat, a ring, and the tracks of bare feet, going south. Going home."]]},
			{"to": "maid", "next": "Bring Veronika the ring", "say": [["maid", "He is here. He came in an hour ago with his feet in rags, and he has not stopped saying sorry, because he lost the ring."], ["matthias", "Then give him this, and let him ask you once more."], ["maid", "Oh! Oh, you wonderful man. Andreas! Andreas, get up, you have to ask me again!", "warm"]]}],
		"late": ["maid", "On Thursday at ten. You are invited, axe and all."]},
	{"id": "soup", "who": "granny", "name": "Soup for the Wall", "hail": ["granny", "You with the kind face. Yes, you. Help an old woman be generous."], "pay": 4, "xp": 80, "point": true,
		"ask": [["granny", "There are forty people sleeping against the town wall. They came down from the burnt villages, and the council says that the gate is not an inn."], ["granny", "I have a pot. It is a very large pot. What I do not have is anything to put into it."]],
		"steps": [{"bring": "food", "n": 4, "next": "Bring Kreszenz four pieces of food for her pot", "say": [["granny", "Bread and ham. Do you know what the first one said to me? She said, I cannot pay. I said, my girl, neither can I."], ["matthias", "And the council?"], ["granny", "The burgomaster came down himself to forbid it. He has had two bowls.", "warm"]]}],
		"late": ["granny", "Sixty now, and three of them can cook. I am hardly needed any more. It is wonderful."]},
	{"id": "toll", "who": "burgher", "name": "The Honest Toll", "hail": ["burgher", "Ah! A man with an axe, and no master. Do you take commissions?"], "pay": 26, "xp": 120,
		"ask": [["burgher", "Somebody has put a chain across the road to Grenzfeld, and takes a toll. I am a merchant, I respect a toll. But they do not want money."], ["burgher", "They ask every carter for the name of his youngest child. And then they let him pass, very politely.", "fear"]],
		"steps": [
			{"at": [8, 0.38, 14.0], "foes": ["shield", "reaver", "ringer", "runner"], "next": "Find the toll on the road to Grenzfeld"},
			{"at": [8, 0.38, 14.0], "do": "Take the toll book", "thing": "cart", "next": "Look for the book they wrote the names in", "say": [["matthias", "Sixty-one names, in a neat hand, with a tick beside eleven of them. The last one has no tick. Clara, aged three. Daughter of Pankraz."]]},
			{"to": "burgher", "next": "Bring Pankraz the toll book", "say": [["matthias", "You passed that chain yourself."], ["burgher", "I was in a hurry. I thought, what harm is there in a name? I have not slept since.", "grief"], ["matthias", "The book is burned. Go home and sit by her bed all the same."], ["burgher", "Take the purse. No, take it. It is the first honest money I have spent this year."]]}],
		"late": ["burgher", "Clara asked me today why I look at her so much. I said, because the light is good."]},
	{"id": "wager", "who": "youth", "name": "The Gallows Wager", "hail": ["youth", "Hey! Hey, are you afraid of ghosts? I am asking for a friend."], "pay": 4, "xp": 70, "gift": ["schnapps", 2],
		"ask": [["youth", "I made a bet. I said I would go to the effigy on the Moosheim road at night, and bring back the bell that hangs on it."], ["youth", "I went. And it turned its head. So I ran, and I told them that I did it, and tomorrow they want to see the bell.", "fear"]],
		"steps": [
			{"at": [6, 0.40, 16.0], "do": "Take the bell from the effigy", "thing": "effigy", "next": "Fetch the bell from the effigy on the road to Moosheim", "say": [["matthias", "Straw, rope, and an old bell. The head turns with the wind. Mostly."]]},
			{"to": "youth", "next": "Bring Wastl his bell", "say": [["youth", "You did it! Did it move? It moved, did it not?"], ["matthias", "It was the wind. Tell them the truth, boy. That you ran, and that you were right to."], ["youth", "They would laugh at me for a year! Though, well. Better than going back there.", "warm"]]}],
		"late": ["youth", "I told them. They laughed for a while. And then three of them said that they had run away from it, too."]},
	{"id": "sledge", "who": "man_1", "name": "Flour for Kaltental", "hail": ["man_1", "Matthias! Wait. You are going out there anyway, are you not?"], "pay": 8, "xp": 60,
		"ask": [["man_1", "My brother went to Unterau for flour this morning. He should have been back by noon."], ["man_1", "The road is not long. That is what frightens me. Nobody needs a whole day for a road like that.", "fear"]],
		"steps": [
			{"at": [0, 0.317, 18.0], "foes": ["runner", "runner"], "next": "Look for the flour sledge on the road to Unterau"},
			{"at": [0, 0.317, 18.0], "do": "Look over the sledge", "thing": "cart", "next": "Look over what is left on the road", "say": [["matthias", "The flour is all here. And there are footprints, running, in good order. He got away from them."]]},
			{"to": "man_1", "next": "Tell Jakob in Kaltental what you found", "say": [["matthias", "He ran, Jakob. And he ran well. They had the sledge, and not him."], ["man_1", "He came in by the back door while you were gone. He is under the table, and he will not come out. But he is under my table!", "warm"]]}],
		"late": ["man_1", "He came out from under the table for the bread. I knew he would."]},
	{"id": "cough", "who": "woman_1", "name": "The Open Window", "hail": ["woman_1", "Matthias, have you a moment? It is about the little one."], "pay": 5, "xp": 60,
		"ask": [["woman_1", "Anni coughs, all night long. Hanne says that she needs herbs, and Hanne has none left."], ["woman_1", "Juniper, resin, anything that still grows. Two handfuls would do. I cannot leave her alone to go and look."]],
		"steps": [{"bring": "herb", "n": 2, "next": "Bring Greta two winter herbs for Anni", "say": [["woman_1", "Smell that! That is a whole summer, in a pot."], ["woman_1", "She is asleep. Do you hear it? No, you do not. That is the best thing I have not heard all week.", "warm"]]}],
		"late": ["woman_1", "She was out in the snow again today. I should have asked you for a rope."]},
	{"id": "pipe", "who": "man_2", "name": "A Drink for Ferdl", "hail": ["man_2", "Rauch! Come here. My legs are no good, and yours are."], "pay": 4, "xp": 50, "gift": ["schnapps", 1],
		"ask": [["man_2", "There is a man lying beside the road to Lindtal. He has been lying there for thirty years. Ferdl. We were in the same company."], ["man_2", "Every Christmas I take him a drink. This year I would not get past the bridge. Here is the bottle. Do not drink it yourself, he would notice."]],
		"steps": [
			{"at": [3, 0.1375, -11.0], "do": "Pour the drink out on the grave", "thing": "grave", "next": "Take Ferdl his drink, beside the road to Lindtal", "say": [["matthias", "From Anton. He says that you still owe him four kreuzer."]]},
			{"to": "man_2", "next": "Tell Old Anton that it is done", "say": [["man_2", "And? Did he say anything?"], ["matthias", "He asked whether there was any more."], ["man_2", "Ha! That is him. That is him, all over.", "warm"]]}],
		"late": ["man_2", "Next year I will go myself. One way or the other."]},
	{"id": "walkers", "who": "theres", "name": "The Sleepwalkers", "hail": ["woman_1", "Do you sleep well, stranger? Then you are not from this side of the street."], "pay": 14, "xp": 90,
		"ask": [["woman_1", "My husband gets up at night, and walks out onto the moor with his eyes closed. Then my neighbour. Then her boy."], ["woman_1", "I tie him to the bed. In the morning the knots are open. There is a bell out there, on the road to Wolfsgrund. I hear it too, by now.", "fear"]],
		"steps": [
			{"at": [22, 0.805, 13.0], "foes": ["ringer", "runner", "runner"], "next": "Find whoever rings on the road to Wolfsgrund"},
			{"at": [22, 0.805, 13.0], "do": "Put out the light by the bell", "thing": "lantern", "next": "Put out the light they were following", "say": [["matthias", "Bare footprints. They all lead here, and they all turn round again. Not one of them went on. Not yet."]]},
			{"to": "theres", "next": "Tell Theres that it is quiet now", "say": [["woman_1", "I untied him. I sat on the edge of the bed, and I waited."], ["woman_1", "He snores! I had forgotten how terribly he snores. I could kiss you.", "warm"]]}],
		"late": ["woman_1", "Now I am the one who cannot sleep. The noise! It is wonderful."]},
	{"id": "ham", "who": "florian", "name": "The Abbot's Ham", "hail": ["youth", "Psst! You there! Are you, by any chance, not a monk?"], "pay": 4, "xp": 60, "point": true,
		"ask": [["youth", "I have done something terrible. There was a ham in the pantry. The abbot's ham, for Christmas Day. And now there is not."], ["youth", "It was good. God forgive me, it was so good. If you could bring me some meat, anything that looks like a ham from far away?"]],
		"steps": [{"bring": "meat", "n": 1, "next": "Bring Florian a piece of game", "say": [["youth", "That is a leg of something! In the dark it will do. I will put a cloth over it."], ["youth", "I am going to confess it anyway. But I am going to confess it after dinner.", "warm"]]}],
		"late": ["youth", "I confessed. For my penance I have to cook for a month. They do not know me very well."]},
	{"id": "spring", "who": "afra", "name": "Cold Water", "hail": ["maid", "Oh, thank God, somebody large! Would you look at something for me?"], "pay": 14, "xp": 90,
		"ask": [["maid", "Our spring comes out of the ground hot. It has been hot since the Romans. Since yesterday it is as cold as a priest's handshake."], ["maid", "Something is sitting on it, up by the road. I threw a stone at it. It threw the stone back.", "fear"]],
		"steps": [
			{"at": [9, 0.794, 13.0], "foes": ["brute", "runner"], "next": "See what sits on the spring, on the road to Salzbrück"},
			{"at": [9, 0.794, 13.0], "do": "Clear the ice from the spring", "thing": "well", "next": "Clear the spring", "say": [["matthias", "Horn, and hair, and frozen straw. It has built itself a nest in here. There. Now it runs."]]},
			{"to": "afra", "next": "Tell Afra that the spring is clear", "say": [["maid", "It is steaming! Half the village is sitting in it already, with their hats on."], ["maid", "You could use a bath too, if I may say so. I may, I think.", "warm"]]}],
		"late": ["maid", "There is always a place in the hot water for you. Bring your own towel."]},
	{"id": "runaway", "who": "ruf", "name": "One Man Short", "hail": ["man_1", "Quietly. The captain must not hear this. Have you a minute?"], "pay": 12, "xp": 100,
		"ask": [["man_1", "One of us went over the wall last night. Lenz. He is nineteen. He wanted to be home for Christmas."], ["man_1", "The captain counts us at sundown. If there is one short, he has to hang him. He would hate it, and he would do it. Bring me the boy back, before he counts."]],
		"steps": [
			{"at": [12, 0.037, 13.0], "foes": ["reaver", "runner"], "next": "Find Lenz on the road to Rauristor"},
			{"at": [12, 0.037, 13.0], "do": "Look under the crate", "thing": "horse", "next": "Look where the boy was hiding", "say": [["matthias", "You can come out, Lenz. They are dead, and I am not from the captain. Run back, and be there when he counts. Your bread is on the wall."]]},
			{"to": "ruf", "next": "Tell Corporal Ruf about the boy", "say": [["man_1", "He came back over the wall ten minutes ago. He was counted. All of them were there."], ["man_1", "And the captain looked at the snow on his boots, and said nothing. He is not a bad man, our captain. He only counts very exactly.", "warm"]]}],
		"late": ["man_1", "Lenz has leave until Epiphany. The captain says that he miscounted the days."]},
	{"id": "coach", "who": "balthes", "name": "The Last Post", "hail": ["burgher", "You there! Have you seen a coach? Yellow, two horses, very late?"], "pay": 18, "xp": 110,
		"ask": [["burgher", "I am the postmaster of this gate. It is a great honour, and there is no post. The Christmas coach is four days late."], ["burgher", "People come and ask me, every morning, with their hats in their hands. I have begun to go out by the back door."]],
		"steps": [
			{"at": [11, 0.808, 13.0], "foes": ["marksman", "reaver", "runner"], "next": "Look for the coach on the road to Föhrenbad"},
			{"at": [11, 0.808, 13.0], "do": "Take the post bag", "thing": "cart", "next": "Take the post out of the wreck", "say": [["matthias", "They took the horses, and they left the letters. Nobody is afraid of letters. They should be."]]},
			{"to": "balthes", "next": "Bring the post to Balthes at Rauristor", "say": [["burgher", "Thirty-one letters! And one of them is, wait. That is my name. That is my brother's hand."], ["burgher", "He is alive. He has a shop in Ulm. He has a shop, and he writes that I should be ashamed for not writing!", "warm"]]}],
		"late": ["burgher", "I have written to Ulm. Eleven pages. The coachman wants to charge me by weight."]},
	{"id": "star", "who": "wendel", "name": "A Star Made of Silver", "hail": ["man_2", "You have been in the rock. I can see it on your hands. Let me ask you something."], "pay": 5, "xp": 80, "point": true,
		"ask": [["man_2", "My grandson went down with the others. He was eleven, he carried the lamps. Every year he asked me to make him a star for the tree. I said, next year."], ["man_2", "I want to make it now. But they give me no silver, because I am old, and because he is dead. Bring me three pieces.", "grief"]],
		"steps": [{"bring": "ore", "n": 3, "next": "Bring Wendel three pieces of silver", "say": [["man_2", "Six points. He wanted six, not five. He was very exact about it."], ["man_2", "I hung it down there, where the ladder ends. It turns a little. There is no wind down there, and it turns.", "warm"]]}],
		"late": ["man_2", "I go down every evening and have a look. It is still turning."]},
	{"id": "masks", "who": "notburga", "name": "Three Masks", "hail": ["granny", "You with the axe. Are you strong enough to carry something, and not to look at it?"], "pay": 15, "xp": 120,
		"ask": [["granny", "My three boys wore the masks, every winter. It was a game. Then one winter they went up, and they did not come down."], ["granny", "The masks came back. They were lying on my doorstep, side by side. And at night they are not where I put them. Take them away, and burn them.", "fear"]],
		"steps": [
			{"at": [17, 0.1065, 11.0], "do": "Burn the three masks", "thing": "lantern", "next": "Burn the masks outside the village, on the road to Gletschertor", "say": [["matthias", "They do not burn like wood. They burn like something that is holding its breath. Somebody is coming."]]},
			{"at": [17, 0.1065, 11.0], "foes": ["reaver", "reaver", "brute"], "next": "Three have come for the masks"},
			{"to": "notburga", "next": "Tell Notburga that it is done", "say": [["matthias", "There were three who came for them."], ["granny", "Three. Was one of them very tall?"], ["matthias", "Yes."], ["granny", "Ignaz. He was always the tall one. Thank you. Now I know where they are, and that they are not cold.", "grief"]]}],
		"late": ["granny", "I still lay the table for four. It is only a habit. Nobody comes any more."]},
	{"id": "ice", "who": "leonhard", "name": "The Woman in the Ice", "hail": ["man_1", "You came over the glacier? Did you look down? Did you see anybody?"], "pay": 11, "xp": 90,
		"ask": [["man_1", "My wife went into a crevasse, eleven years ago, on Christmas Eve. The ice moves. Everything that it takes, it gives back at the bottom."], ["man_1", "Zenta says that there is a light in the ice, by the road down to the last farm. I have been standing here since morning. I cannot make myself go.", "grief"]],
		"steps": [
			{"at": [19, 0.03, -13.0], "do": "Look into the ice", "thing": "lantern", "next": "Look into the ice on the road to the last farm", "say": [["matthias", "There she is. She is young. She has a red scarf on, and she is looking up. She looks as if somebody had just called her."]]},
			{"to": "leonhard", "next": "Tell Leonhard whom you saw", "say": [["man_1", "A red scarf. I gave her that one. That same morning."], ["matthias", "She has not grown a day older, Leonhard."], ["man_1", "No. And look at me. She will laugh. I will go down now, and let her laugh at me.", "warm"]]}],
		"late": ["man_1", "We brought her home. I told her everything, all eleven years. It took until morning."]},
	{"id": "kings", "who": "regina", "name": "Gold and Nothing Else", "hail": ["woman_1", "You there, have you got a good heart? I am missing a king."], "pay": 5, "xp": 60, "gift": ["gingerbread", 2],
		"ask": [["woman_1", "The children go from door to door as the three kings. I have gold, that is a brass button. I have frankincense, that is a sock."], ["woman_1", "But the third one has nothing to carry, and he cries. He needs myrrh. Bring me a winter herb, whatever it is, as long as it smells of far away."]],
		"steps": [{"bring": "herb", "n": 1, "next": "Bring Regina a winter herb for the third king", "say": [["woman_1", "He carries it with both hands. He has not let anybody else smell it."], ["woman_1", "They were at our door just now. I knew all three of them, and I still went down on my knees.", "warm"]]}],
		"late": ["woman_1", "The third king is asleep, with his crown on. We could not get it off."]},
	{"id": "signal", "who": "kilian", "name": "The Other Fire", "hail": ["man_1", "Stand still a moment. When you came up the road, did you see a light?"], "pay": 20, "xp": 120,
		"ask": [["man_1", "We light a fire on the wall every night. That is the rule. Since Sunday, somebody down the road lights one too. As soon as ours burns, his burns."], ["man_1", "I put ours out. His went out. I lit it again. And he waved.", "fear"]],
		"steps": [
			{"at": [14, 0.7537, -11.0], "foes": ["marksman", "reaver", "shield"], "next": "Find the other fire on the road to Obergmünd"},
			{"at": [14, 0.7537, -11.0], "do": "Put the fire out", "thing": "lantern", "next": "Put out the other fire", "say": [["matthias", "From here one can count them all, up on the wall. Every head, and every hour. They were writing it down."]]},
			{"to": "kilian", "next": "Tell Kilian at Karfels whose fire it was", "say": [["matthias", "They were counting you. They had a list of who stands on the wall, and when he is tired."], ["man_1", "Was I on it?"], ["matthias", "You are never tired, it says."], ["man_1", "Ha! I will have that in writing. I will hang it over my bed.", "warm"]]}],
		"late": ["man_1", "We change the hours every night now. And nobody waves back."]},
	{"id": "enemy", "who": "emmeram", "name": "The Old Enemy", "hail": ["man_2", "Stop there, and do not laugh. I need meat, and it is not for me."], "pay": 4, "xp": 60, "gift": ["bolt", 6],
		"ask": [["man_2", "There is a wolf behind my barn. An old one, with half an ear. The other half is hanging in my kitchen. We have been trying to kill each other for fourteen years."], ["man_2", "Now he has no teeth, and I have no eyes. He is lying there in the snow, starving. That is no way to win. Bring me two pieces of meat for him."]],
		"steps": [{"bring": "meat", "n": 2, "next": "Bring Emmeram two pieces of game for his wolf", "say": [["man_2", "I cut it up small. He looked at me as if I had insulted his mother. And then he ate."], ["man_2", "When he is on his feet again, I will chase him off. I will chase him off very slowly.", "warm"]]}],
		"late": ["man_2", "He is lying by the stove. If you tell anybody in the village, I will shoot you."]},
]
## Another way to go about it, for whoever asks the right thing when a task is given. Game.state.paths remembers who went it:
## {"mill": 1}. [what he says he will do instead of the plain thing, what he asks, what they say to that, the steps, what they say long after]
const OTHER := {
	"mill": {"plain": "I will go down there", "ask": "Where would a frightened boy run?", "say": [["matthias", "Never mind the mill. Where would a frightened boy run?"], ["kunz", "To where it is warm. To Rosa, in Salzbrück. She has never turned a child away from her stove."]],
		"steps": [
			{"to": "rosa", "next": "Ask Rosa in Salzbrück about the miller's boy", "say": [["rosa", "A boy with flour in his hair? He slept behind my stove for two nights, and he would not say what he had seen. Then he went on to Sankt Kolman, with the beggars."]]},
			{"to": "ambros", "next": "Look for the boy at Sankt Kolman", "say": [["ambros", "He is upstairs, ruling lines for me. He does it beautifully. He will not go near a wheel of any kind."], ["ambros", "They are grinding bells down there, he says. He carried a piece of one all this way, inside his shirt.", "fear"]]},
			{"to": "kunz", "next": "Tell Kunz where his boy is", "say": [["matthias", "He is alive, Kunz. He is in Sankt Kolman, and he draws straight lines."], ["kunz", "Straight lines? That boy? Then let the mill grind what it likes. I will nail the door shut, and on Sunday I will walk over there and look at a line.", "warm"]]}],
		"late": ["kunz", "He showed me a whole page of them. I have hung it up over the flour chest."]},
	"goose": {"plain": "I will find you game", "ask": "Would they eat fish?", "say": [["matthias", "It is Christmas Eve. Would they eat fish?"], ["rosa", "Carp. On Christmas Eve, of course, carp! My mother would have slapped me for forgetting it. Bring me four, or anything with fins."]],
		"steps": [{"bring": "fish", "n": 4, "next": "Bring Rosa four fish", "say": [["rosa", "Every one of them has asked for a scale to put into his purse. It is supposed to bring money. I had forgotten that people still believe in money.", "warm"]]}],
		"late": ["rosa", "I found a fish scale under every pillow. I have not the heart to sweep them out."]},
	"salt": {"plain": "I will look for the cart", "ask": "Who ordered it?", "say": [["matthias", "Who ordered it?"], ["lorenz", "The abbey. There was a seal on the letter. Ask Brother Ambros, if you like. He writes everything down."]],
		"steps": [
			{"to": "ambros", "next": "Ask Ambros at Sankt Kolman about the order", "say": [["ambros", "We have ordered no salt since Michaelmas. And this seal has not been used here for three hundred years. Where is that cart now?", "fear"]]},
			{"at": [7, 0.55, 13.0], "foes": ["reaver", "marksman", "shield"], "next": "Find the cart before it is unloaded, on the road to Sankt Kolman"},
			{"at": [7, 0.55, 13.0], "do": "Burn what is on the cart", "thing": "cart", "next": "Burn what is on the cart", "say": [["matthias", "Masks. Forty of them, and every one is made for a child. Burn. All of you, burn."]]},
			{"to": "lorenz", "next": "Tell Lorenz who writes with that seal", "say": [["matthias", "Your customer has been dead for three hundred years, and he pays in old silver."], ["lorenz", "Then I have shaken hands with him. He had gloves on. He said, it is cold where I come from.", "fear"]]}],
		"late": ["lorenz", "I look at every seal twice now. And I shake no hands."]},
	"light": {"plain": "I will go and look", "ask": "Who told you that he ran off?", "say": [["matthias", "Who told you that he ran off?"], ["gretl", "Everybody! With the miller's sister, they said. Ask Kunz in Unterau. She was his aunt."]],
		"steps": [
			{"to": "kunz", "next": "Ask Kunz in Unterau about his aunt", "say": [["kunz", "My aunt? With a man? She took the veil at Sankt Kolman, that same winter. She told nobody, because nobody asked. Is that what they have been saying for forty years?"]]},
			{"at": [22, 0.62, 30.0], "do": "Look at the light in the ice", "thing": "lantern", "next": "Follow the light on the road between Moosheim and Wolfsgrund", "say": [["matthias", "A lantern, frozen in. There is a hand round the handle. He was going the right way. He was nearly there."]]},
			{"to": "gretl", "next": "Tell Gretl both things", "say": [["matthias", "The miller's sister became a nun, Gretl. And your husband went through the ice, with the lantern in his hand, on the way to the midwife."], ["gretl", "Then there was never anybody else. Forty years, and there was never anybody else. Is it not dreadful? I could dance.", "warm"]]}],
		"late": ["gretl", "I have written to the nuns. I owe a dead woman an apology."]},
	"page": {"plain": "I will fetch the book", "ask": "Who else has seen this hand?", "say": [["matthias", "Who else has seen this hand?"], ["ambros", "Whoever sells ink, perhaps, or salt. Lorenz in Salzbrück takes letters from everybody. Show him this page."]],
		"steps": [
			{"to": "lorenz", "next": "Show Lorenz in Salzbrück the page", "say": [["lorenz", "Put that away! I know that hand. He orders from me. He always writes on the evening before, and he always knows how many it will be.", "fear"], ["lorenz", "There is an order for tomorrow. Three candles and one small coffin. No name."]]},
			{"to": "ambros", "next": "Bring Ambros what Lorenz told you", "say": [["ambros", "One small coffin. Then we know his next line before he has written it."], ["ambros", "I will write tonight, too. The names of all the children in eleven parishes, one by one, and behind every one of them: lives. Let us see who has more ink.", "anger"]]}],
		"late": ["ambros", "It is morning, and they all live. My hand hurts abominably. I have never been so glad of anything."]},
	"frost": {"plain": "I will bring you fish", "ask": "Would resin and herbs do?", "say": [["matthias", "I know resin from the war. Would that do?"], ["barbara", "Resin? Who taught you that, a surgeon or a horse doctor? Yes. Resin, juniper, whatever still grows out there. Bring me five handfuls."]],
		"steps": [{"bring": "herb", "n": 5, "next": "Bring Barbara five herbs", "say": [["barbara", "It smells like a church in here now. Two of them have fallen asleep. They have not slept for a week."], ["barbara", "Ten fingers, all of them. I counted them twice. It is a pleasure, counting to ten.", "warm"]]}],
		"late": ["barbara", "I have written your salve down. I called it the horse doctor's."]},
	"peace": {"plain": "I will bring it in writing", "ask": "When did your men last drink a beer?", "say": [["matthias", "Captain, when did your men last drink a beer?"], ["dorn", "What kind of a question is that? In the summer. Of last year.", "anger"]],
		"steps": [{"bring": "drink", "n": 3, "next": "Bring Captain Dorn something to drink for his men", "say": [["dorn", "This is good beer. There is no such beer in a war. In a war it all goes to the staff."], ["matthias", "No. There is not."], ["dorn", "Then somebody is brewing again. Then somebody has hops, and time. It is over. My God. It is really over.", "grief"], ["dorn", "Open the gate. And somebody give this man a mug."]]}],
		"late": ["dorn", "We are learning to sit down without our boots on. It takes practice."]},
	"bell": {"plain": "I will find you silver", "ask": "Would old coins do?", "say": [["matthias", "Would old coins do? With a bishop on them?"], ["matz", "What? Coins? Silver is silver! Who has old silver? Lorenz? Lorenz has everything!"]],
		"steps": [
			{"to": "lorenz", "next": "Ask Lorenz in Salzbrück for his old silver", "say": [["lorenz", "That silver? Take it. I have wanted it out of the house since it came in. The cat will not go near the chest."]]},
			{"to": "matz", "next": "Bring Matz the old silver", "say": [["matz", "It screamed when it went into the pot. Did you hear that? Even I heard that!"], ["matz", "And now listen to it. Clear as a girl. Whatever that silver was before, it belongs to us now.", "warm"]]}],
		"late": ["matz", "On quiet nights it hums by itself. It is learning a carol, I think."]},
	"knock": {"plain": "I will go to the shaft", "ask": "Is any of this written down?", "say": [["matthias", "Is any of this written down somewhere?"], ["traudl", "The dead of this valley are in the book at Sankt Kolman. If there is a page about us, Brother Ambros has it."]],
		"steps": [
			{"to": "ambros", "next": "Ask Ambros at Sankt Kolman for the page about Eisenau", "say": [["ambros", "Here. The plague year. Lower gallery closed by order of the council. Twenty-two men. And then, in another ink: God forgive us, they are knocking.", "grief"]]},
			{"at": [15, 0.24, 15.0], "foes": ["brute", "runner", "runner"], "next": "Go to the old air shaft on the road to Windisch"},
			{"at": [15, 0.24, 15.0], "do": "Read the names into the shaft", "thing": "mine_frame", "next": "Read the names into the shaft", "say": [["matthias", "Twenty-two names. It knocked after every one of them. And after the last one it stopped."]]},
			{"to": "traudl", "next": "Tell Traudl what you did", "say": [["traudl", "It stopped an hour ago. The whole village is standing in the street and listening. What did you do?"], ["matthias", "I said their names. That was all they wanted. Somebody was to know that they were there."], ["traudl", "Then leave me that page. We will read it aloud, every year.", "grief"]]}],
		"late": ["traudl", "The children know the names by heart already. They skip rope to them."]},
	"sheep": {"plain": "I will follow them", "ask": "Who watches the ice at night?", "say": [["matthias", "North is the ice. Who watches it at night?"], ["urban", "Zenta, in Gletschertor. She sees everything that goes over. If nineteen sheep went past, she will have counted them."]],
		"steps": [
			{"to": "zenta", "next": "Ask Zenta in Gletschertor about the sheep", "say": [["zenta", "Nineteen. At midnight, one behind the other, and in step. There was a child on the back of the first one, asleep. I have been a guide for twelve years, and I took off my hat."]]},
			{"to": "urban", "next": "Tell Urban what Zenta saw", "say": [["urban", "Asleep on Liese? She never let anybody ride on her. She bites."], ["matthias", "She did not bite."], ["urban", "Then they have more sense than the lot of us. I will leave the gate open. Let them come home when they are done.", "warm"]]}],
		"late": ["urban", "They are back, all nineteen. Liese bit me. I was never so happy."]},
	"wolves": {"plain": "I will bring you hides", "ask": "Has nobody any cloth to spare?", "say": [["matthias", "Has nobody any cloth to spare?"], ["jakob", "Spare? No. But Pankraz in Salzbrück has a store full of it that nobody buys. You would have to talk him out of it. I would rather face a boar."]],
		"steps": [
			{"to": "burgher", "next": "Talk to Pankraz in Salzbrück about his cloth", "say": [["burgher", "Grey cloth, eleven bales of it. Who buys grey before Epiphany? Nine children, you say, and four coats?"], ["burgher", "Take it. No, put your purse away. I will call it advertising. And I will not tell my wife.", "warm"]]},
			{"to": "jakob", "next": "Bring Jakob the cloth", "say": [["jakob", "He gave it to you? Pankraz? Did you hold the axe while you were talking to him?"], ["matthias", "It hung on my back the whole time."], ["jakob", "Then it is a miracle. I will not tell the priest, he would want it for the church.", "warm"]]}],
		"late": ["jakob", "Nine grey coats out there in the snow. From up here they look like a very small regiment."]},
	"soup": {"plain": "I will fill your pot", "ask": "Who sits on this council?", "say": [["matthias", "Who sits on this council?"], ["granny", "Pankraz, for one. He is not a bad man. He has only never been hungry. Go and tell him about it."]],
		"steps": [
			{"to": "burgher", "next": "Talk to Pankraz about the people by the wall", "say": [["matthias", "There are forty people by the wall. You voted for that."], ["burgher", "I voted for order. Nobody said anything about forty. How many of them are children?"], ["burgher", "Take the barley from my cart, all of it. And do not say who it is from. I have a name to lose.", "grief"]]},
			{"to": "granny", "next": "Bring Kreszenz the barley", "say": [["granny", "Two sacks! From whom? You may not say? Then it is from Pankraz. He was a dear little boy, you know. He always gave away half his bread, and then he cried about it.", "warm"]]}],
		"late": ["granny", "He comes by every evening, and asks what it smells of. I give him the ladle. He is getting quite good at it."]},
	"wager": {"plain": "I will fetch you the bell", "ask": "Does it have to be that bell?", "say": [["matthias", "Does it have to be that bell?"], ["youth", "It is a small one, all green, and it sounds awful. Matz in Obergmünd throws away bells like that! But that would be lying. More lying."]],
		"steps": [
			{"to": "matz", "next": "Ask Matz in Obergmünd for a bell that is no good", "say": [["matz", "A bell for a liar? I have just the thing! It cracked while I was cooling it. Listen! Like a sick goat! Take it, take it!"]]},
			{"to": "youth", "next": "Bring Wastl the cracked bell", "say": [["youth", "That sounds nothing like it! They will know at once!"], ["matthias", "Yes. It is cracked, like your story. Ring it, and then tell them how it really was. They will be laughing already."], ["youth", "That is, hm. That is really quite clever. I hate it.", "warm"]]}],
		"late": ["youth", "Now everybody wants to ring it. I am taking half a kreuzer for a go."]},
	"sledge": {"plain": "I will look for him", "ask": "Would he have stopped anywhere?", "say": [["matthias", "Would he have stopped anywhere on the way?"], ["man_1", "Stopped? At Kunz's, perhaps, for the flour. And for the warm stove, and for a mug, and, oh, I am going to kill him."]],
		"steps": [
			{"to": "kunz", "next": "Ask Kunz in Unterau about Jakob's brother", "say": [["kunz", "The one from Kaltental? He is asleep on my flour sacks. Something ran after his sledge, he says, and he will not go home in the dark."], ["matthias", "Then let him sleep. I will tell them."]]},
			{"to": "man_1", "next": "Tell Jakob in Kaltental where his brother is", "say": [["matthias", "He is lying on Kunz's flour sacks, Jakob, and he is snoring."], ["man_1", "Snoring! I have been digging his grave in my head since noon, and he is snoring! Thank you, Matthias. I will be very angry tomorrow.", "warm"]]}],
		"late": ["man_1", "He came home white from head to foot. Anni thought that he was a ghost."]},
	"cough": {"plain": "I will find you herbs", "ask": "Since when does she cough?", "say": [["matthias", "Since when does she cough?"], ["woman_1", "Since she sleeps with the window open. She says that she has to hear the little bell, over by the road to Wolfsgrund. We have no bell over there.", "fear"]],
		"steps": [
			{"at": [4, 0.179, -13.0], "foes": ["ringer", "runner"], "next": "Find the little bell by the road to Wolfsgrund"},
			{"to": "woman_1", "next": "Tell Greta what was ringing", "say": [["matthias", "It was one of them, with a bell on a stick. He stood where he could see her window."], ["woman_1", "Every night? Every night, and I told her that she was dreaming.", "fear"], ["woman_1", "She shut the window herself just now. She said, he is not there any more. How does she know that?"]]}],
		"late": ["woman_1", "The cough is gone. She sleeps in my bed now, and she kicks like a horse."]},
	"ham": {"plain": "I will bring you some meat", "ask": "Why not simply tell him?", "say": [["matthias", "Why do you not simply tell him?"], ["youth", "The abbot? I have never even seen the abbot! They say he is very strict. Could you ask Brother Ambros? You could say it was a friend of yours."]],
		"steps": [
			{"to": "ambros", "next": "Ask Brother Ambros about the abbot's ham", "say": [["matthias", "A friend of mine has eaten the abbot's ham."], ["ambros", "Has he? Good. The abbot died in October. I put it there myself. The boy is as thin as a candle, and he would never have taken it as a present.", "warm"]]},
			{"to": "florian", "next": "Tell Florian about the abbot", "say": [["matthias", "It was your ham, Florian. It was yours from the beginning."], ["youth", "Mine? But then I did not steal it. Then I only, oh. Then there might be another one.", "warm"]]}],
		"late": ["youth", "There was another one. I shared it. Well. I shared the end of it."]},
}
## What those say who have nothing to ask, or before a task of theirs begins.
const IDLE := {"severin": ["severin", "Come in, come in. There is a place laid, and soup. There always is."]}

## Nearer to the fire than this and it blinds more than it lights.
const WARM := 2.2

var story: Director
var wilds: Wilds
var town: Town
var _here := {}
var _things := {}
var _stands := {}
var _t := 0.0


static func step_of(id: String) -> int:
	return int(Game.state.tasks.get(id, -2))


## The steps of the way he has chosen, and what they say when it is long done.
static func steps(q: Dictionary, paths: Dictionary = Game.state.paths) -> Array:
	return OTHER[q.id].steps if int(paths.get(q.id, 0)) == 1 and OTHER.has(q.id) else q.steps


static func late(q: Dictionary) -> Array:
	return OTHER[q.id].late if int(Game.state.paths.get(q.id, 0)) == 1 and OTHER.has(q.id) else q.late


## A task that someone gave him and that is not finished yet.
static func open() -> Array:
	return TASKS.filter(func(q: Dictionary) -> bool: return step_of(q.id) >= 0) + Jobs.open()


static func giver(q: Dictionary) -> String:
	return Director.NAMES.get(q.who, "Notice board")


static func finished() -> Array:
	return TASKS.filter(func(q: Dictionary) -> bool: return step_of(q.id) == -1)


## How much of a kind of goods he carries.
static func carried(kind: String) -> int:
	if kind == "ore":
		return Game.state.ore
	var n := 0
	for id: String in Game.state.goods:
		if Rules.GOODS[id].kind == kind:
			n += Game.count(id)
	return n


## Gives n of a kind away, the cheapest first.
static func _hand_over(kind: String, n: int) -> void:
	if kind == "ore":
		Game.state.ore -= n
		return
	var ids: Array = Game.state.goods.keys().filter(func(id: String) -> bool: return Rules.GOODS[id].kind == kind)
	ids.sort_custom(func(a: String, b: String) -> bool: return Rules.GOODS[a].get("sells", Rules.GOODS[a].get("price", 0)) < Rules.GOODS[b].get("sells", Rules.GOODS[b].get("price", 0)))
	for id: String in ids:
		var k := mini(n, Game.count(id))
		Game.state.goods[id] = Game.count(id) - k
		n -= k


static func voice(who: String) -> String:
	return PEOPLE[who][4] if PEOPLE[who].size() > 4 else who


func village(who: String) -> Array:
	if PEOPLE[who][0] == Town.KALTENTAL:
		return ["Kaltental"]
	return wilds.valley.wide.plan.places[PEOPLE[who][0]]


## The fire in the middle of a village, or what comes nearest to one.
func _hearth(i: int) -> Vector3:
	var p: Array = wilds.valley.wide.plan.places[i]
	for b: Array in p[6]:
		if b[0] == "fire":
			return Vector3(b[1], 0, b[2])
	return Vector3(p[1], 0, p[3])


func home(who: String) -> Vector3:
	if PEOPLE[who][0] == Town.KALTENTAL:
		return wilds.valley.terrain.ground(Vector3(PEOPLE[who][1], 0, PEOPLE[who][2]))
	return _round_fire(PEOPLE[who][0], PEOPLE[who][1], PEOPLE[who][2])


func _round_fire(i: int, far: float, turn: float) -> Vector3:
	var c := _hearth(i)
	return wilds.valley.terrain.ground(c + Vector3(sin(turn), 0, cos(turn)) * (far + WARM))


## A place beside a road, a part of the way along it.
func place(at: Array) -> Vector3:
	var l: Array = wilds.valley.wide.plan.roads[at[0]]
	var i := clampi(int(at[1] * (l.size() - 1)), 1, l.size() - 2)
	var a := Vector2(l[i - 1][0], l[i - 1][1])
	var d := (Vector2(l[i + 1][0], l[i + 1][1]) - a).normalized()
	var q: Vector2 = Vector2(l[i][0], l[i][1]) + d.orthogonal() * at[2]
	return wilds.valley.terrain.ground(Vector3(q.x, 0, q.y))


## Where a task leads next.
func target(q: Dictionary) -> Vector3:
	var s: Dictionary = steps(q)[step_of(q.id)]
	if s.has("at"):
		return place(s.at)
	if s.has("board"):
		return Jobs.where(self, s.board)
	# Whoever is asleep is behind their own door
	var found := town.whereabouts(s.get("to", q.who))
	return found if found != Vector3.INF else home(s.get("to", q.who))


## Whom a task leads to next, or "" if it leads to a place.
static func whom(q: Dictionary) -> String:
	var s: Dictionary = steps(q)[step_of(q.id)]
	return "" if s.has("at") or s.has("board") else s.get("to", q.who)


## Whoever it is in flesh and blood, while they are about: a mark on them walks along with them.
func body(who: String) -> Actor:
	var a: Variant = _here.get(who, story.cast.get(who) if PEOPLE.has(who) and ours(who) else null)
	# In some chapters one of them is an enemy: nobody to speak with then
	return a if is_instance_valid(a) and a is Actor and a.visible else null


## Whoever has something to ask of him, in the places he has seen: [who, where].
func seekers() -> Array:
	var out := []
	for q: Dictionary in TASKS:
		if step_of(q.id) == -2:
			var at := home(q.who)
			if Fog.seen(at.x, at.z):
				var found := town.whereabouts(q.who)
				out.append([q.who, found if found != Vector3.INF else at])
	return out


## Somebody here has something to ask of him, or waits for what he brings.
func wants(who: String) -> bool:
	return not asks(who).is_empty() or TASKS.any(func(q: Dictionary) -> bool: return step_of(q.id) >= 0 and (steps(q)[step_of(q.id)].get("to", "") == who or q.who == who and steps(q)[step_of(q.id)].has("bring")))


func marks() -> Array:
	var on := func(who: String, at: Vector3) -> Variant: return body(who) if PEOPLE.has(who) and body(who) else at
	return seekers().map(func(q: Array) -> Array: return ["ask", on.call(q[0], q[1]), 240.0]) + open().filter(func(q: Dictionary) -> bool: return Game.state.track != "task:" + q.id).map(func(q: Dictionary) -> Array: return ["task", on.call(whom(q), target(q)), 900.0])


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or story.player == null or Game.state.mission < 1 or story.inside != "" or story.hud.in_cinema():
		return
	_t = 0.4
	var p := story.player.global_position
	for who: String in WORK:
		_keep(who)
	for q: Dictionary in TASKS + Jobs.open():
		_follow(q, p)


func places() -> Array:
	return wilds.valley.wide.plan.places


## Whoever tells the news knows of somebody who needs help. Returns who it is, the nearest first, or "".
func tell_of() -> String:
	var best := ""
	var least := INF
	for q: Dictionary in TASKS:
		var d := home(q.who).distance_to(story.player.global_position)
		if step_of(q.id) == -2 and not "lead_" + q.who in Game.state.known and town._place != PEOPLE[q.who][0] and d < least:
			least = d
			best = q.who
	if best != "":
		Waysides.know("lead_" + best)
	return best


## Those he has heard of and not spoken with yet.
static func leads() -> Array:
	return TASKS.filter(func(q: Dictionary) -> bool: return step_of(q.id) == -2 and "lead_" + q.who in Game.state.known)


## The task somebody would like to give him and has not yet, or nothing.
func asks(who: String) -> Dictionary:
	for q: Dictionary in TASKS:
		if q.who == who and step_of(q.id) == -2:
			return q
	return {}


## One of them has stepped into the street, or gone from it. Town knows when.
func arrived(who: String, a: Actor) -> void:
	_here[who] = a
	if not ours(who):
		story.cast[who] = a


## Kaltental's own belong to the story, which sends them about: whoever lies in a bed there is only their likeness.
static func ours(who: String) -> bool:
	return PEOPLE[who][0] == Town.KALTENTAL


func gone(who: String) -> void:
	_here.erase(who)
	if not ours(who) and story.cast.has(who):
		story.cast.erase(who)


## The place of work stands as long as the village does, whether they are there or asleep.
func _keep(who: String) -> void:
	var near: bool = town._place == PEOPLE[who][0]
	if near and not _stands.has(who) and Mats.expect(goods(who)):
		_set_up(who)
	elif not near and _stands.has(who):
		_stands[who].queue_free()
		_stands.erase(who)
		if _stands.is_empty():
			for o: String in WORK:
				Mats.forget(goods(o))


static func goods(who: String) -> Array:
	var s: Array = STANDS[WORK[who]]
	return [s[0]] + s[3].map(func(q: Array) -> String: return q[0])


func table(who: String) -> Vector3:
	var c := _hearth(PEOPLE[who][0])
	var out := (home(who) - c) * Vector3(1, 0, 1)
	var side := out.normalized().cross(Vector3.UP)
	var land := wilds.valley.terrain
	var at := c + out + out.normalized() * 0.3
	# On whichever side of them there is no road
	if land.ways(at.x + side.x * 1.55, at.z + side.z * 1.55).r > land.ways(at.x - side.x * 1.55, at.z - side.z * 1.55).r + 0.1:
		side = -side
	return land.ground(at + side * 1.55)


## The table or shelf beside someone, with what they use or sell on it.
func _set_up(who: String) -> void:
	var s: Array = STANDS[WORK[who]]
	var at := table(who)
	var c := _hearth(PEOPLE[who][0])
	var turn := atan2(c.x - at.x, c.z - at.z)
	var root := Node3D.new()
	add_child(root)
	_stands[who] = root
	var stand := wilds.valley.place(s[0], at, turn + s[2], s[1], -1, 0.0, true, root)
	# The scanned table is one to sit on the floor by
	if s[0] == "WoodenTable_01":
		stand.scale.y *= 1.6
	for q: Array in s[3]:
		wilds.valley._put_on(q[0], at + Vector3(q[1], 0, q[2]).rotated(Vector3.UP, turn), q[3], q[5] if q.size() > 5 else 2.6, root, q[4])
	wilds.valley._tops.clear()


## The place of a step that is due: whoever waits there, or what stands there to be looked at.
func _follow(q: Dictionary, p: Vector3) -> void:
	var n := step_of(q.id)
	var key: String = "task_" + q.id
	var s: Dictionary = steps(q)[n] if n >= 0 else {}
	var at := place(s.at) if s.has("at") else Vector3.INF
	var near := at != Vector3.INF and p.distance_to(at) < 170.0
	if s.has("foes"):
		if not wilds._live.has(key):
			if near:
				Person.expect(s.foes.map(func(k: String) -> String: return Rules.foe(k).who))
			if p.distance_to(at) < 130.0 and (story.hud.dark() or not Paths.seen(at)):
				var there := wilds._spawn(key, s.foes, at, 4.0)
				if q.has("wanted"):
					Wanted.watch(self, there[0], q.wanted)
		elif wilds._all_dead(wilds._live[key]):
			wilds._live.erase(key)
			_on(q)
		elif p.distance_to(at) > 180.0:
			wilds._leave(key)
	# What stands there is already standing there while they guard it
	var thing := ""
	for k: Dictionary in steps(q).slice(maxi(n, 0)) if n >= 0 else []:
		if k.has("thing") and (k == s or s.get("at") == k.at):
			thing = k.thing
			at = place(k.at)
	near = thing != "" and p.distance_to(at) < 300.0
	if near and not _things.has(q.id):
		var root := Node3D.new()
		add_child(root)
		_things[q.id] = root
		_show(thing, at, root)
	elif not near and _things.has(q.id) and (p.distance_to(_things[q.id].get_meta("at", p)) > 320.0 or n >= 0 and thing == "" and p.distance_to(_things[q.id].get_meta("at", p)) > 90.0):
		_things[q.id].queue_free()
		_things.erase(q.id)
	if s.has("do") and near and not story.spots.any(func(o: Dictionary) -> bool: return o.get("task", "") == q.id):
		var o := story.spot(at, s.do, func() -> void: _look(q), 3.4, func() -> bool: return step_of(q.id) == n and not story.busy)
		o["task"] = q.id


func _show(thing: String, at: Vector3, root: Node3D) -> void:
	root.set_meta("at", at)
	var turn := fposmod(at.x * 0.7 + at.z, TAU)
	match thing:
		"lantern":
			wilds.valley.place("wooden_lantern_01", at + Vector3.UP * 0.02, turn, 1.0, -1, 0.3, false, root)
			Fire.make(root, at + Vector3.UP * 0.18, 0.12, 2.2, 13.0)
		"horse":
			var crate := wilds.valley.place("wooden_crate_02", at, turn, 1.0, -1, 0.3, true, root)
			var toy := MeshInstance3D.new()
			toy.mesh = Beast.shapes()["horse"]
			toy.material_override = Mats.surface("plank_old", 0.1)
			toy.scale = Vector3.ONE * 0.13
			root.add_child(toy)
			toy.global_position = Vector3(at.x, crate.global_position.y + 0.62, at.z)
			toy.rotation.y = turn
			toy.reparent(crate)
			# He is asked to look at it, so it must stay
			crate.get_parent().set_meta("kept", true)
		"treasure_chest":
			wilds.valley.place("treasure_chest", at, turn, 1.0, -1, 0.3, true, root)
		_:
			var side := Vector3(sin(turn), 0, cos(turn)) * (4.6 if thing == "ruin" else 1.4)
			var stand := wilds.valley.terrain.ground(at - side)
			wilds.valley.build([thing, stand.x, stand.y, stand.z, turn], root)


## One step further.
func _on(q: Dictionary) -> void:
	var n := step_of(q.id) + 1
	story.spots = story.spots.filter(func(o: Dictionary) -> bool: return o.get("task", "") != q.id)
	if n < steps(q).size():
		Game.state.tasks[q.id] = n
		story.hud.gain(steps(q)[n].next, Look.BONE, "quests")
		Sound.play("name", -9.0)
	else:
		Game.state.tasks[q.id] = -1
		story.moment("deed", null, [q.name, "Task finished", 3.4, Look.BRASS, "quests"])
		Sound.play("victory", -4.0)
		Game.add_coins(q.pay)
		Game.add_xp(q.xp)
		if q.has("gift"):
			Game.add_goods(q.gift[0], q.gift[1])
		if q.has("point"):
			Game.state.points += 1
			story.hud.gain("A skill point", Look.BRASS, "points")
	wilds.save()


func _look(q: Dictionary) -> void:
	story.player.act("kneel_work", 1.6, Vector3.INF, 1.4)
	for l: Array in steps(q)[step_of(q.id)].say:
		story.bark(l[0], l[1])
	_on(q)


## News first, then business, then whatever he would like to know about them.
func _talk(who: String) -> void:
	var due := {}
	for q: Dictionary in TASKS:
		var n := step_of(q.id)
		if n < 0 or not due.is_empty():
			continue
		var s: Dictionary = steps(q)[n]
		if s.get("to", "") == who or s.has("bring") and q.who == who and carried(s.bring) >= s.n:
			due = q
	var q := asks(who) if due.is_empty() else {}
	var way: Dictionary = OTHER.get(q.get("id", ""), {})
	var rows := []
	if not _here.has(who) or not story.meet(_here[who], voice(who), Director.NAMES[who]):
		return
	if not due.is_empty():
		var s: Dictionary = steps(due)[step_of(due.id)]
		if s.has("bring"):
			_hand_over(s.bring, s.n)
		await _lines(s.say)
	elif not q.is_empty():
		await _lines(q.ask)
		rows.append(["yes", way.get("plain", "I will see to it"), "quests"])
		if not way.is_empty():
			rows.append(["way", way.ask, "subtitles"])
	else:
		for o: Dictionary in TASKS:
			# To a customer they say it once
			if o.who == who and step_of(o.id) == -1 and not (Rules.SHOPS.has(who) and Game.flag("late_" + o.id)):
				Game.set_flag("late_" + o.id)
				await _lines([late(o)])
				break
		if IDLE.has(who) and not TASKS.any(func(o: Dictionary) -> bool: return o.who == who):
			await _lines([IDLE[who]])
	if Rules.SHOPS.has(who) and due.is_empty():
		rows.append(["trade", "Show me what you have", "trade"])
	var said := await story.converse(who, rows, "Goodbye" if q.is_empty() else "Not today")
	if not q.is_empty():
		match said:
			"yes": await _lines([Town.REPLY.yes])
			"way": await _lines(way.say)
			"": await _lines([Town.REPLY.no])
	story.part()
	if not due.is_empty():
		_on(due)
	elif said in ["yes", "way"]:
		if said == "way":
			Game.state.paths[q.id] = 1
		Game.state.tasks[q.id] = 0
		story.moment("man", _here.get(who, story.player), [q.name, "New task", 3.4, Look.BONE, "quests", steps(q)[0].next])
		if not Game.flag("told_track"):
			Game.set_flag("told_track")
			story.hud.tip("quests", "Choose in the book which task the compass follows", 9.0)
		wilds.save()
	elif said == "trade":
		story._trade(who)
	elif not q.is_empty():
		town._declined[who] = Time.get_ticks_msec() + 180000
	else:
		for o: Dictionary in TASKS:
			if o.who == who and step_of(o.id) >= 0:
				story.hud.gain(steps(o)[step_of(o.id)].next, Look.BONE, "quests")


func _lines(lines: Array) -> void:
	for l: Array in lines:
		await story.say(l[0], l[1], l[2] if l.size() > 2 else "")
