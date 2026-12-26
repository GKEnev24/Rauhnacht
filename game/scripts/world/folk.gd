class_name Folk
extends Node3D
## The people outside the valley, and what they ask for. They live where their village stands, and only while it does.
## A task is a row of steps; Game.state.tasks remembers how far it has come (-1 when it is done).

## who: [village in wide.json, metres from its fire, angle, pose, name of the trade they follow]
const PEOPLE := {
	"kunz": [0, 2.6, 0.4, "arms_folded"], "rosa": [1, 2.7, 0.2, "idle"], "lorenz": [1, 3.4, 2.4, "idle"], "gretl": [2, 2.2, 1.0, "lean"],
	"ambros": [3, 2.8, 0.8, "pray"], "barbara": [5, 2.6, 0.3, "idle"], "dorn": [6, 2.4, 1.2, "arms_folded"], "ilse": [7, 2.7, 0.5, "idle"],
	"matz": [8, 2.8, 1.5, "arms_folded"], "traudl": [9, 2.6, 0.9, "idle"], "urban": [11, 2.5, 0.6, "lean"], "zenta": [12, 2.6, 1.1, "arms_folded"],
	"severin": [14, 3.0, 0.7, "sit"], "franzi": [15, 2.4, 0.4, "crouch"], "jakob": [16, 2.5, 0.8, "lean"],
	"burgher": [1, 3.2, 1.3, "arms_folded"], "granny": [1, 3.0, 5.2, "idle"], "maid": [8, 3.0, 0.3, "idle"], "youth": [0, 3.2, 5.2, "lean"],
}
## They let him come to them.
const STAY := {"severin": true, "ambros": true, "franzi": true, "dorn": true, "gretl": true}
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
	{"id": "mill", "who": "kunz", "name": "The Mill at Night", "hail": ["kunz", "You there, with the axe! Have you a moment for a miller?"], "pay": 40, "xp": 90,
		"ask": [["kunz", "You have an axe. Good. My wheel turns at night, Rauch, and there is no water in the race. It froze on Saint Barbara's day."], ["kunz", "My boy went down to look. That was three nights ago. Something is being ground down there, and it is not corn.", "fear"]],
		"steps": [
			{"at": [5, 0.22, 16.0], "foes": ["runner", "ringer", "reaver"], "next": "Go down to Kunz's mill beside the road to Salzbrück"},
			{"at": [5, 0.22, 16.0], "do": "Look between the millstones", "thing": "ruin", "next": "Look into the mill", "say": [["matthias", "Bronze. They were grinding church bells to dust, so that nobody could ring them again."]]},
			{"to": "kunz", "next": "Tell Kunz what was in the mill", "say": [["kunz", "And my boy? Say it. I have been saying it to myself for three days.", "grief"], ["matthias", "His shoes are gone from the door, and so is the bread. He walked away from there, Kunz. On his own feet."], ["kunz", "Then I will leave a lantern in the window. Until he sees it. However long that is.", "warm"]]}],
		"late": ["kunz", "The lantern is lit. He always was slow, that boy."]},
	{"id": "goose", "who": "rosa", "name": "A Goose for Sixty", "hail": ["rosa", "You look like somebody who knows where meat comes from. Come here a moment."], "pay": 50, "xp": 60,
		"ask": [["rosa", "Sixty people are sleeping in my house tonight, and not one of them is paying. I promised them goose for Christmas."], ["rosa", "There is no goose. There has been no goose since the Swedes. Bring me meat, and I will lie about the rest."]],
		"steps": [{"bring": "meat", "n": 3, "next": "Bring Rosa three pieces of game", "say": [["rosa", "They said grace over it. Sixty people, and you could have heard the snow. Nobody has asked what it was."], ["matthias", "What will you tell them if they do?"], ["rosa", "Goose. I am an innkeeper, not a saint.", "warm"]]}],
		"late": ["rosa", "Upstairs they are singing. Badly. I would not have it stop for all the salt in Salzbrück."]},
	{"id": "salt", "who": "lorenz", "name": "Forty Pounds of Salt", "hail": ["lorenz", "A word, sir. Quietly, if you please."], "pay": 70, "xp": 120,
		"ask": [["lorenz", "I sell steel to anyone who comes home from the war with coins and no manners. But salt is my trade, and one cart of it is missing."], ["lorenz", "It left for the abbey a week ago. The horse came back alone. It had bells plaited into its mane.", "fear"]],
		"steps": [
			{"at": [7, 0.55, 13.0], "foes": ["reaver", "marksman", "shield"], "next": "Find the salt cart on the road to Sankt Kolman"},
			{"at": [7, 0.55, 13.0], "do": "Open the carter's box", "thing": "cart", "next": "Look at what the cart carried", "say": [["matthias", "There is no salt in this. There are masks. Forty of them, and every one is made for a child."]]},
			{"to": "lorenz", "next": "Tell Lorenz what his cart carried", "say": [["matthias", "It was never salt."], ["lorenz", "He paid in old silver. A bishop's head on every coin. I thought, a pious man, why look under the lid?", "fear"], ["matthias", "Next time, look."], ["lorenz", "I burned the rest of his order. I kept nothing. Take this, it is his money, and I cannot sleep in the same house with it."]]}],
		"late": ["lorenz", "I weigh every sack myself now. And I look under every lid."]},
	{"id": "light", "who": "gretl", "name": "The Light on the Moor", "hail": ["gretl", "Young man! Your eyes are good. Come and look at something for me."], "pay": 15, "xp": 90,
		"ask": [["gretl", "Do you see it? No, you are looking at the moon. Lower. By the lake. It has been there every Christmas Eve for forty years."], ["gretl", "My husband went out that way to fetch the midwife, and never came back. They told me he had run off. With the miller's sister, they said."], ["gretl", "I am too old to walk over there. And I think I have been afraid of what I would find. Go and look for me.", "grief"]],
		"steps": [
			{"at": [22, 0.62, 30.0], "do": "Look at the light in the ice", "thing": "lantern", "next": "Follow the light on the road between Moosheim and Wolfsgrund", "say": [["matthias", "A lantern, frozen in. There is a hand round the handle. He was going the right way. He was nearly there."]]},
			{"to": "gretl", "next": "Tell Gretl what the light was", "say": [["matthias", "He did not run off, Gretl. He went through the ice. He was carrying the lantern, and the road to the midwife was right in front of him."], ["gretl", "Forty years I have cursed that man at every meal. Oh, my dear. Oh, you good, stupid man.", "grief"], ["gretl", "Is it not dreadful? I have not been this happy since the wedding.", "warm"]]}],
		"late": ["gretl", "It did not burn last night. He knows that I know."]},
	{"id": "page", "who": "ambros", "name": "The Unwritten Dead", "hail": ["ambros", "Forgive me. You have been to places where I cannot go. May I ask you something?"], "pay": 35, "xp": 120,
		"ask": [["ambros", "I keep the book of the dead for eleven parishes. Every name, every day. It is a quiet office."], ["ambros", "In the book from Grenzfeld there are names in a hand that is not mine. The village burned in November. The names were written in October.", "fear"], ["ambros", "The church chest is still there, under the ashes. I must know who wrote in it."]],
		"steps": [
			{"at": [8, 0.94, 14.0], "foes": ["reaver", "ringer", "runner", "runner"], "next": "Go to the burnt village of Grenzfeld"},
			{"at": [8, 0.94, 14.0], "do": "Open the church chest", "thing": "treasure_chest", "next": "Find the church chest of Grenzfeld", "say": [["matthias", "Every house, name by name. The whole village. And at the bottom one more line, with tonight's date. It has not been filled in."]]},
			{"to": "ambros", "next": "Bring the book to Ambros at Sankt Kolman", "say": [["ambros", "It is a beautiful hand. An old hand. Nobody has made that letter so for three hundred years."], ["matthias", "Then burn it."], ["ambros", "No. I will fill in the last line myself, with the name of the one who wrote it. Let us see how he likes to be expected.", "anger"]]}],
		"late": ["ambros", "The page has begun to smoke at the edges. I find that encouraging."]},
	{"id": "frost", "who": "barbara", "name": "Black Fingers", "hail": ["barbara", "Stop. Show me your fingers. And then I have something to ask of you."], "pay": 40, "xp": 60,
		"ask": [["barbara", "Sit, and take your gloves off. All ten? Good. Eleven people came in this week, and I could not count to ten on any of them."], ["barbara", "Hot water does nothing for it. Fish oil does. Bring me fish, and do not tell me about the smell."]],
		"steps": [{"bring": "fish", "n": 3, "next": "Bring Barbara three fish", "say": [["barbara", "Good. The liver is what I want. You may have the opinion of the rest of it."], ["barbara", "The girl by the window will keep her hand. She plays the fiddle. I thought you would like to know what you did today.", "warm"]]}],
		"late": ["barbara", "Listen. That is her, upstairs. She only knows the one carol."]},
	{"id": "peace", "who": "dorn", "name": "The War Is Over", "hail": ["dorn", "Halt! Who goes there? Speak, or be shot at!"], "pay": 60, "xp": 120,
		"ask": [["dorn", "Halt. Whose are you? The Emperor's? Then come to the fire. We have held this place for two years, and nobody has relieved us.", "anger"], ["matthias", "Captain, the war is over. They signed the peace in October."], ["dorn", "That is what the last one said. He was a spy. I would need to see it written, and sealed. I have my orders."]],
		"steps": [
			{"to": "lorenz", "next": "Ask Lorenz in Salzbrück for a printed copy of the peace", "say": [["matthias", "I need the peace. The one they printed."], ["lorenz", "It was nailed to the salt office. Take it. Nobody reads it any more. People looked at it for a day, and then they went to look for bread."]]},
			{"to": "dorn", "next": "Bring the peace to Captain Dorn in Hohenwart", "say": [["dorn", "The twenty-fourth of October. It is the right seal."], ["dorn", "I hanged two men for desertion in November. They said they were going home for Christmas. They said it was over.", "grief"], ["matthias", "What were their names?"], ["dorn", "Paul Riedl. Hannes Vogt. I will take them home myself. Open the gate. All of you, go home. That is an order."]]}],
		"late": ["dorn", "The gate is open. It is a strange thing to look at, an open gate."]},
	{"id": "letter", "who": "ilse", "name": "The Longest Road", "hail": ["ilse", "Are you travelling far? I hope so. I have waited two years for somebody who is."], "pay": 90, "xp": 220, "point": true,
		"ask": [["ilse", "There is a letter behind my bar. It has been there longer than I have. For Severin, at the farm they call Am Ende."], ["ilse", "That is the other end of the world. Thirty kilometres, over every pass there is. No carter will take it, and I cannot throw it in the stove."]],
		"steps": [{"to": "severin", "next": "Carry the letter to Severin at Am Ende, the last farm in the north", "say": [["severin", "Sit down. The place is laid. It is laid every Christmas Eve, for whoever comes. Nobody has come yet, but the soup is good."], ["matthias", "I have a letter for you. From the south."], ["severin", "Read it to me. My eyes are only good for snow now."], ["matthias", "Dear father. The war cannot last another winter. Keep my place at the table. I am coming home. It is dated seven years ago.", "grief"], ["severin", "Seven years. Well. It is a long road, and he never could pass an inn.", "grief"], ["severin", "Then the place stays laid. But tonight you sit in it. Eat. Somebody ought to.", "warm"]]}],
		"late": ["ilse", "You carried it all that way? Then the next one who drinks here drinks on Severin."]},
	{"id": "bell", "who": "matz", "name": "A Voice for the Bell", "hail": ["matz", "Come here! No, closer! I want you to hit something for me!"], "pay": 30, "xp": 100,
		"ask": [["matz", "Knock on it. Go on. You hear that? Dead. I cast it from soldiers' buckles and a cannon, and it sounds like soldiers' buckles and a cannon."], ["matz", "It wants silver. Not much. Silver is what lets a bell sing. And there are things in these woods that cannot bear to hear it."]],
		"steps": [{"bring": "ore", "n": 6, "next": "Bring Matz six pieces of silver ore", "say": [["matz", "Stand back, and cover your ears. No. Do not cover them. Listen."], ["matz", "There. It was a cannon at Nördlingen. It killed I do not know how many. Now it will call them in to supper.", "warm"]]}],
		"late": ["matz", "They heard it as far as Karfels last night. And something in the wood heard it, too, and went the other way."]},
	{"id": "knock", "who": "traudl", "name": "Three Knocks", "hail": ["traudl", "Stand still. Do you hear that, under your boots?"], "pay": 65, "xp": 130,
		"ask": [["traudl", "Put your ear to the rock. Three knocks, and then a pause. That is how a miner says: I am alive, dig here."], ["traudl", "All my people are up here. I have counted them twice.", "fear"], ["traudl", "There is an old air shaft beside the Windisch road. The knocking is loudest there."]],
		"steps": [
			{"at": [15, 0.24, 15.0], "foes": ["brute", "runner", "runner"], "next": "Go to the old air shaft on the road to Windisch"},
			{"at": [15, 0.24, 15.0], "do": "Listen at the shaft", "thing": "mine_frame", "next": "Listen at the air shaft", "say": [["matthias", "It is not coming from the rock. There is a wall across the shaft, made of brick. Somebody closed it from this side."]]},
			{"to": "traudl", "next": "Tell Traudl about the wall", "say": [["traudl", "A wall. My grandmother told me about a wall. There was a sickness in the lower gallery, in the plague year, and they closed it."], ["matthias", "With the shift still inside."], ["traudl", "She said they knocked for nine days. We will open it tomorrow, and carry them out, and say every name. Then perhaps it will be quiet.", "grief"]]}],
		"late": ["traudl", "Twenty-two of them. They were sitting in a row, holding hands. It is quiet now."]},
	{"id": "sheep", "who": "urban", "name": "Nineteen Sheep", "hail": ["urban", "Have you met any sheep on the road? Nineteen of them?"], "pay": 35, "xp": 90,
		"ask": [["urban", "Nineteen. I had nineteen when it got dark, and in the morning I had none. No blood, no wolf. The gate was shut."], ["urban", "They went north, all in one line. Sheep do not walk in a line. I would go myself, but I have this leg, and I am afraid."]],
		"steps": [
			{"at": [17, 0.45, 18.0], "do": "Look at the ring in the snow", "thing": "effigy", "next": "Follow the tracks beside the road to Gletschertor", "say": [["matthias", "They stood in a ring here all night, close together, facing outward. And in the middle, where it is dry, somebody small was sleeping."]]},
			{"at": [17, 0.52, -16.0], "foes": ["runner", "runner", "runner", "reaver"], "next": "Drive off what the sheep were standing against"},
			{"to": "urban", "next": "Tell Urban about his sheep", "say": [["matthias", "They kept somebody warm. A child. They stood round it until morning, and then they walked on with it."], ["urban", "Sheep do not do that."], ["matthias", "These did."], ["urban", "Then I do not want them back. Not before spring. Let them see it home.", "warm"]]}],
		"late": ["urban", "Seven came back this morning. One of them had a red thread round its neck, tied in a bow."]},
	{"id": "guides", "who": "zenta", "name": "Six Ropes", "hail": ["zenta", "Which way did you come? Over the ice? Then I need to talk to you."], "pay": 80, "xp": 150,
		"ask": [["zenta", "There were seven guides in Gletschertor. We take people over the ice. Now there are six ropes on the wall, and I am the seventh guide.", "grief"], ["zenta", "Something sits above the road to Karfels and calls down in our voices. It knows all our names. It called mine last night."]],
		"steps": [
			{"at": [16, 0.5, 17.0], "foes": ["brute", "ringer", "marksman", "reaver"], "next": "Find what calls on the road between Karfels and Gletschertor"},
			{"at": [16, 0.5, 17.0], "do": "Cut down the ropes", "thing": "cage", "next": "Cut down the guides' ropes", "say": [["matthias", "Six badges, six knots. It wore them round its neck, and it had left room for one more."]]},
			{"to": "zenta", "next": "Bring the badges to Zenta", "say": [["zenta", "Lenz. Big Toni. Little Toni. The Huber brothers. And Vroni. She taught me the knots."], ["zenta", "I will hang them by the door. Whoever wants to be a guide here must learn their names first, and only then the knots."]]}],
		"late": ["zenta", "Two girls from the village came to ask about the ropes. I told them the names. They came back the next day."]},
	{"id": "horse", "who": "franzi", "name": "One Word", "hail": ["franzi", "Mister! Mister! Are you brave, or do you only look it?"], "pay": 10, "xp": 90, "gift": ["gingerbread", 3],
		"ask": [["franzi", "My brother is under the table. He came back from the masked people, but he does not talk. I do it for him. He says good evening."], ["franzi", "He had a wooden horse. I carved the ears. They took it. If he had the horse, I think he would come out.", "grief"]],
		"steps": [
			{"at": [20, 0.3, 14.0], "foes": ["runner", "runner", "shield"], "next": "Look for the masked ones on the road to Sankt Kolman"},
			{"at": [20, 0.3, 14.0], "do": "Pick up the wooden horse", "thing": "horse", "next": "Find the wooden horse", "say": [["matthias", "One ear is longer than the other. This is it."]]},
			{"to": "franzi", "next": "Bring the horse to Franzi in Lindtal", "say": [["franzi", "You found it! Wait here. Wait. I have to go under the table."], ["franzi", "He took it. And he said a word. He said, horse. Mama is crying now, but it is the good kind.", "warm"], ["franzi", "This is for you. We baked them for Christmas. He says, thank you. No, he really said it."]]}],
		"late": ["franzi", "He said four words today. One of them was my name."]},
	{"id": "wolves", "who": "jakob", "name": "Winter Coats", "hail": ["jakob", "You move like a hunter. Have you got some time for an old one?"], "pay": 45, "xp": 70,
		"ask": [["jakob", "There are nine children in Wolfsgrund, and four coats. They go out in turns."], ["jakob", "I was a good shot, before my hands began to shake. I still have bolts to sell, and I still know what a hide is good for. Bring me four of them, hide or fur."]],
		"steps": [{"bring": "pelt", "n": 4, "next": "Bring Jakob four hides or furs", "say": [["jakob", "The smallest one asked me whether it was from Saint Nicholas. I said, no. From a man with an axe."], ["matthias", "What did he say?"], ["jakob", "He said, good. He said Nicholas frightens him. Strange child.", "fear"]]}],
		"late": ["jakob", "All nine of them are out there, throwing snow. Listen to that. I had forgotten the noise."]},
	{"id": "ring", "who": "maid", "name": "Married on Thursday", "hail": ["maid", "Please, wait. You came by the road, did you not? Did you see a man in a green hat?"], "pay": 45, "xp": 110,
		"ask": [["maid", "Andreas went to Karfels to fetch the ring. We are to be married on Thursday. He should have been back on Sunday.", "fear"], ["maid", "My mother says that he has thought better of it. He has not. He sold his boots for that ring."]],
		"steps": [
			{"at": [14, 0.42, 15.0], "foes": ["reaver", "runner", "runner"], "next": "Look for Andreas on the road to Karfels"},
			{"at": [14, 0.42, 15.0], "do": "Look into the cage", "thing": "cage", "next": "Look into the cage beside the road", "say": [["matthias", "It is empty, and the lock is broken from the inside. A green hat, a ring, and the tracks of bare feet, going south. Going home."]]},
			{"to": "maid", "next": "Bring Veronika the ring", "say": [["maid", "He is here. He came in an hour ago with his feet in rags, and he has not stopped saying sorry, because he lost the ring."], ["matthias", "Then give him this, and let him ask you once more."], ["maid", "Oh! Oh, you wonderful man. Andreas! Andreas, get up, you have to ask me again!", "warm"]]}],
		"late": ["maid", "On Thursday at ten. You are invited, axe and all."]},
	{"id": "soup", "who": "granny", "name": "Soup for the Wall", "hail": ["granny", "You with the kind face. Yes, you. Help an old woman be generous."], "pay": 12, "xp": 80, "point": true,
		"ask": [["granny", "There are forty people sleeping against the town wall. They came down from the burnt villages, and the council says that the gate is not an inn."], ["granny", "I have a pot. It is a very large pot. What I do not have is anything to put into it."]],
		"steps": [{"bring": "food", "n": 4, "next": "Bring Kreszenz four pieces of food for her pot", "say": [["granny", "Bread and ham. Do you know what the first one said to me? She said, I cannot pay. I said, my girl, neither can I."], ["matthias", "And the council?"], ["granny", "The burgomaster came down himself to forbid it. He has had two bowls.", "warm"]]}],
		"late": ["granny", "Sixty now, and three of them can cook. I am hardly needed any more. It is wonderful."]},
	{"id": "toll", "who": "burgher", "name": "The Honest Toll", "hail": ["burgher", "Ah! A man with an axe, and no master. Do you take commissions?"], "pay": 85, "xp": 120,
		"ask": [["burgher", "Somebody has put a chain across the road to Grenzfeld, and takes a toll. I am a merchant, I respect a toll. But they do not want money."], ["burgher", "They ask every carter for the name of his youngest child. And then they let him pass, very politely.", "fear"]],
		"steps": [
			{"at": [8, 0.38, 14.0], "foes": ["shield", "reaver", "ringer", "runner"], "next": "Find the toll on the road to Grenzfeld"},
			{"at": [8, 0.38, 14.0], "do": "Take the toll book", "thing": "cart", "next": "Look for the book they wrote the names in", "say": [["matthias", "Sixty-one names, in a neat hand, with a tick beside eleven of them. The last one has no tick. Clara, aged three. Daughter of Pankraz."]]},
			{"to": "burgher", "next": "Bring Pankraz the toll book", "say": [["matthias", "You passed that chain yourself."], ["burgher", "I was in a hurry. I thought, what harm is there in a name? I have not slept since.", "grief"], ["matthias", "The book is burned. Go home and sit by her bed all the same."], ["burgher", "Take the purse. No, take it. It is the first honest money I have spent this year."]]}],
		"late": ["burgher", "Clara asked me today why I look at her so much. I said, because the light is good."]},
	{"id": "wager", "who": "youth", "name": "The Gallows Wager", "hail": ["youth", "Hey! Hey, are you afraid of ghosts? I am asking for a friend."], "pay": 14, "xp": 70, "gift": ["schnapps", 2],
		"ask": [["youth", "I made a bet. I said I would go to the effigy on the Moosheim road at night, and bring back the bell that hangs on it."], ["youth", "I went. And it turned its head. So I ran, and I told them that I did it, and tomorrow they want to see the bell.", "fear"]],
		"steps": [
			{"at": [6, 0.40, 16.0], "do": "Take the bell from the effigy", "thing": "effigy", "next": "Fetch the bell from the effigy on the road to Moosheim", "say": [["matthias", "Straw, rope, and an old bell. The head turns with the wind. Mostly."]]},
			{"to": "youth", "next": "Bring Wastl his bell", "say": [["youth", "You did it! Did it move? It moved, did it not?"], ["matthias", "It was the wind. Tell them the truth, boy. That you ran, and that you were right to."], ["youth", "They would laugh at me for a year! Though, well. Better than going back there.", "warm"]]}],
		"late": ["youth", "I told them. They laughed for a while. And then three of them said that they had run away from it, too."]},
]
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


func village(who: String) -> Array:
	return wilds.valley.wide.plan.places[PEOPLE[who][0]]


## The fire in the middle of a village, or what comes nearest to one.
func _hearth(i: int) -> Vector3:
	var p: Array = wilds.valley.wide.plan.places[i]
	for b: Array in p[6]:
		if b[0] == "fire":
			return Vector3(b[1], 0, b[2])
	return Vector3(p[1], 0, p[3])


func home(who: String) -> Vector3:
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
	var s: Dictionary = q.steps[step_of(q.id)]
	if s.has("at"):
		return place(s.at)
	if s.has("board"):
		return Jobs.where(self, s.board)
	# Whoever is asleep is behind their own door
	var found := town.whereabouts(s.get("to", q.who))
	return found if found != Vector3.INF else home(s.get("to", q.who))


func marks() -> Array:
	return open().map(func(q: Dictionary) -> Array: return ["task", target(q), 1e9])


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


## The task somebody would like to give him and has not yet, or nothing.
func asks(who: String) -> Dictionary:
	for q: Dictionary in TASKS:
		if q.who == who and step_of(q.id) == -2:
			return q
	return {}


## One of them has stepped into the street, or gone from it. Town knows when.
func arrived(who: String, a: Actor) -> void:
	_here[who] = a
	story.cast[who] = a


func gone(who: String) -> void:
	_here.erase(who)
	if story.cast.has(who):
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
	return wilds.valley.terrain.ground(c + out + side * 1.55 + out.normalized() * 0.3)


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
	var s: Dictionary = q.steps[n] if n >= 0 else {}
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
	for k: Dictionary in q.steps.slice(maxi(n, 0)) if n >= 0 else []:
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
			wilds.valley.place("wooden_crate_02", at, turn, 1.0, -1, 0.3, true, root)
			var toy := MeshInstance3D.new()
			toy.mesh = Beast.shapes()["horse"]
			toy.material_override = Mats.surface("plank_old", 0.1)
			toy.scale = Vector3.ONE * 0.13
			root.add_child(toy)
			toy.global_position = at + Vector3.UP * 0.62
			toy.rotation.y = turn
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
	if n < q.steps.size():
		Game.state.tasks[q.id] = n
		story.hud.gain(q.steps[n].next, Look.BONE, "quests")
		Sound.play("name", -9.0)
	else:
		Game.state.tasks[q.id] = -1
		story.hud.banner(q.name, "Task finished", 3.4, Look.BRASS, "quests")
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
	story.player.enter("cast")
	story.player.person.play("kneel_work", 0.2, 1.4)
	for l: Array in q.steps[step_of(q.id)].say:
		story.bark(l[0], l[1])
	_on(q)


## News first, then business, then the weather.
func _talk(who: String) -> void:
	for q: Dictionary in TASKS:
		var n := step_of(q.id)
		if n < 0:
			continue
		var s: Dictionary = q.steps[n]
		if s.get("to", "") == who or s.has("bring") and q.who == who and carried(s.bring) >= s.n:
			if s.has("bring"):
				_hand_over(s.bring, s.n)
			await _scene(who, s.say)
			_on(q)
			return
	for q: Dictionary in TASKS:
		if q.who == who and step_of(q.id) == -2:
			await _scene(who, q.ask)
			if await story.ask(_here.get(who), ["I will see to it", "Not today"], 20.0) != 0:
				story.bark(Town.REPLY.no[0], Town.REPLY.no[1])
				town._declined[who] = Time.get_ticks_msec() + 180000
				return
			story.bark(Town.REPLY.yes[0], Town.REPLY.yes[1])
			Game.state.tasks[q.id] = 0
			story.hud.banner(q.name, "New task", 3.4, Look.BONE, "quests", q.steps[0].next)
			wilds.save()
			return
	if Rules.SHOPS.has(who):
		story._trade(who)
		return
	for q: Dictionary in TASKS:
		if q.who == who:
			if step_of(q.id) == -1:
				await _scene(who, [q.late])
			else:
				story.hud.gain(q.steps[step_of(q.id)].next, Look.BONE, "quests")
			return
	if IDLE.has(who):
		await _scene(who, [IDLE[who]])


func _scene(who: String, lines: Array) -> void:
	var a: Actor = _here[who]
	var back := a.facing
	story.cine(true, true)
	story.face_to("matthias", a.global_position)
	a.look(story.player.global_position)
	for l: Array in lines:
		await story.say(l[0], l[1], l[2] if l.size() > 2 else "")
	a.look(a.global_position + Vector3(sin(back), 0, cos(back)))
	story.uncine()
