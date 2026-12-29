class_name Wanted
## Six people with a price on their heads, one on each of six notice boards. A notice is work like any other (jobs.gd). Whoever is
## beaten kneels and tells the other half of the story, and Matthias decides: the price, or their thanks. Game.state.finds holds
## "wanted3" for a notice that is settled, and "freed3" as well for one whom he let go.

const ALL := [
	{"board": 0, "foe": "out_caspar", "who": "caspar", "gang": ["soldier", "soldier"], "price": 27, "gift": ["ore", 3],
		"name": "Caspar Rohm", "text": "Deserter. On Saint Barbara's Day he stopped the bread wagon of the poorhouse, with two others, and drove it away. Eleven sacks of flour. The poorhouse has eaten turnips since.",
		"hail": ["caspar", "That is far enough. We have had enough visitors who only wanted to talk."],
		"plea": ["caspar", "The flour is at the burnt mill. There are nineteen children in the cellar there, and the poorhouse was told of them twice. Go and count them."],
		"thanks": ["caspar", "Then I will bake tonight. Take this. It came out of an officer's saddle, and he does not need it."]},
	{"board": 1, "foe": "out_vroni", "who": "vroni", "gang": ["robber", "robber"], "price": 33, "gift": ["candle", 2],
		"name": "Red Vroni", "text": "Set fire to the tithe house on the second Sunday of Advent. The debts of four hundred households went up with it, and the watchman lost his sight. The council wants her before the new year.",
		"hail": ["vroni", "Did the council send you, or are you only cold? It comes to the same thing."],
		"plea": ["vroni", "Four hundred names were in that book. My mother was one, and she had been dead six years. I did not know that anybody slept there. I did not know it."],
		"thanks": ["vroni", "I will go to him. The watchman. I do not know what I will say. Here, I have no use for candles where I am going."]},
	{"board": 5, "foe": "out_gori", "who": "gori", "gang": ["robber", "poacher"], "price": 24, "gift": ["venison", 4],
		"name": "Lame Gori", "text": "Poacher. A forester was found under the ice with a spear wound in him, and it was Gori's spear. He limps on the left side and knows every path. Do not follow him into the trees.",
		"hail": ["gori", "You walk loudly, for a man who hunts. I have heard you since the bend."],
		"plea": ["gori", "He had shot my boy for a hare. One hare. I will not say that I am sorry, so you had better make up your mind."],
		"thanks": ["gori", "You had a child too, somebody said. Then you know. The meat hangs in the tree behind me. Take it all."]},
	{"board": 8, "foe": "out_pater", "who": "pater", "gang": ["robber", "robber"], "price": 36, "gift": ["whetstone", 3],
		"name": "The False Priest", "text": "Goes from farm to farm in a stolen habit and sells a blessing against the masked ones. Two families believed him and left the door unbarred. We have buried both.",
		"hail": ["pater", "Peace be with you, my son! And your purse, if you would be so kind."],
		"plea": ["pater", "They were so frightened, and I had nothing else to sell. I told them to bar the door as well. I am sure I told them. I think that I told them."],
		"thanks": ["pater", "You are a better priest than I was. I will take off the habit. It never did fit across the shoulders."]},
	{"board": 9, "foe": "out_schinder", "who": "schinder", "gang": ["poacher", "robber"], "price": 39, "gift": ["schnapps", 2],
		"name": "The Knacker of Eisenau", "text": "Offers travellers a bed in the storm. Seven went in to him since All Saints. Their boots were sold at the market, in seven sizes. We want him alive, but we will not insist.",
		"hail": ["schinder", "Come in out of the wind, friend. What size are your boots?"],
		"plea": ["schinder", "It was a hard winter, and nobody was looking for them. You would be surprised how seldom anybody is looking. Let me go, and I will go far away. I have been far away before."],
		"thanks": ["schinder", "Ah. A sensible man. They nearly always are, if one asks politely."]},
	{"board": 15, "foe": "out_wolf", "who": "wolf", "gang": ["soldier", "musketeer"], "price": 42, "gift": ["ore", 5],
		"name": "Sergeant Wolf", "text": "He led the men who burned three farms at the pass in October. He wears a silver button from each of them. Whoever brings him in need not buy his own beer in Lindtal again.",
		"hail": ["wolf", "I know that walk. You carried a pike once. Whose side were you on, comrade?"],
		"plea": ["wolf", "I had a paper with an order on it. So did you, at Magdeburg. The only difference between us is that nobody has written your name on a board."],
		"thanks": ["wolf", "I would not have done it. Not for me. Take the buttons. There is a name scratched into the back of each."]},
]
const ANSWERS := ["Stay on your knees. They will come for you.", "Go. And do not come back."]
const BOUND := ["matthias", "It is written on a board. Somebody else can read it to you."]


static func settled(i: int) -> bool:
	return Waysides.found("wanted%d" % i)


## The notice that hangs on this board as long as nobody has seen to it.
static func at_board(folk: Folk, board: int) -> Dictionary:
	for i in ALL.size():
		var w: Dictionary = ALL[i]
		if w.board == board and not settled(i):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(["wanted", i])
			var at := Jobs.site(folk, board, rng)
			if at.is_empty():
				return {}
			var town: String = folk.places()[board][0]
			var q := Jobs._job(board, w.name, w.text, "wanted", w.price, 150, [
				{"at": at, "foes": [w.foe] + w.gang, "thing": "tent", "next": "Find %s near %s" % [w.name, town]},
				{"board": board, "next": "Fetch the price from the board at %s" % town}])
			q.wanted = i
			return q
	return {}


## From the moment they stand there until it is decided what becomes of the one on the notice.
static func watch(folk: Folk, f: Variant, i: int) -> void:
	var story := folk.story
	var tree := folk.get_tree()
	var w: Dictionary = ALL[i]
	while is_instance_valid(f) and not f.awake and f.alive():
		await tree.create_timer(0.2, false).timeout
	if is_instance_valid(f) and f.alive():
		story.bark(w.hail[0], w.hail[1], w.name)
	while is_instance_valid(f) and f.state != "held":
		await tree.create_timer(0.2, false).timeout
	var said := false
	while is_instance_valid(f):
		if story.player.alive() and not story.player.fighting() and not story.busy and story.offer.is_empty() and story.player.flat_to(f) < 5.5:
			if not said:
				said = true
				story.bark(w.plea[0], w.plea[1], w.name)
			var k: int = await story.ask(f, ANSWERS, 30.0)
			if not is_instance_valid(f):
				return
			if k >= 0:
				_settle(folk, f, i, k == 1)
				return
			await tree.create_timer(2.0, false).timeout
		await tree.create_timer(0.2, false).timeout


static func _settle(folk: Folk, f: Foe, i: int, free: bool) -> void:
	var w: Dictionary = ALL[i]
	var story := folk.story
	Game.state.finds.append("wanted%d" % i)
	if free:
		Game.state.finds.append("freed%d" % i)
		# The road is open, and that is worth something to them; the price is not paid
		var q: Dictionary = Game.state.job
		q.pay = w.price / 4
		q.steps[1].next = "Tell the board at %s that the road is open" % folk.places()[w.board][0]
		story.bark(w.thanks[0], w.thanks[1], w.name)
		if w.gift[0] == "ore":
			Game.state.ore += w.gift[1]
			story.hud.gain("%d silver ore" % w.gift[1], Look.BONE, "ore")
		else:
			Game.add_goods(w.gift[0], w.gift[1])
		f.go_free()
		story.moment("man", f, [w.name, "Let go", 2.6, Look.BONE, "wanted"])
	else:
		story.bark(BOUND[0], BOUND[1])
		story.moment("man", f, [w.name, "Taken", 2.6, Look.BRASS, "wanted"])
	if Waysides.count("wanted") == ALL.size():
		Game.state.points += 1
		story.hud.gain("A skill point", Look.BRASS, "points")
		story.moment("deed", null, ["Nobody left on the boards", "Six notices taken down", 4.0, Look.BRASS, "wanted"])
	# Now the work goes on (folk.gd); he himself is there until nobody looks
	folk.wilds._live["task_job"].erase(f)
	folk.wilds.save()
	while is_instance_valid(f) and story.player.flat_to(f) < (45.0 if free else 90.0):
		await folk.get_tree().create_timer(0.5, false).timeout
	if is_instance_valid(f):
		f.queue_free()
