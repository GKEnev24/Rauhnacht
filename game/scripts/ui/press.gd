class_name Press
extends SubViewport
## Gives the icons their substance. Each white shape is drawn once in the material it is made of, all of them on one sheet, and
## from then on they are ordinary pictures that cost nothing.

const CELL := 128
const ACROSS := 16
## Material: the icons made of it. Signs of the menus that show no thing, like arrows and keys, stay plain.
const MADE := {
	"steel": "beak estoc h3 vambraces plate m6 hook f3 b4 dig", "tool": "axe_1 axe_2 axe_3 axe_4 axe_5 b1 b6 b7 b8 b9 blade hammer mace s2 s6 t_cut t_hook t_hurl t_split t_leap t_reap n10 bolt w7 fisher crossbow h4",
	"iron": "lamp snare wheel chain w2 broken lock sfx stew settings horseshoe t_guard t_shove b2 b5 skills n11 g6", "gold": "coins g3 g4 m1 bishop n9 photo level points names w6 f5 w5 bell y4 brass_star nuts",
	"brass": "trade back done fps fullscreen invert_y master music quit reload sensitivity shake voice vsync dodge m4 resume f1 n6 hunthorn house target cross", "leather": "fist bracers r7 buff r4 y1 ledger inventory s1 scavenger m2 r1 sneak", "cloth": "jack n1 n4 n7 n2",
	"wood": "story w1 father marta nobody mill board g5 rod chest s5 y6 n0 n3 r8 camp h5 g2 credits stock sledge fir flag signpost log hayrack", "bone": "antlers b3 y2 hunter dice difficulty g1 n8 h1 h2 fang crown", "bread": "bread gingerbread root soup m3 straws",
	"meat": "ham venison roast r2", "fish": "char trout whitefish burbot pike waller fried h6 perch grayling zander eel huchen", "glass": "flask r3 s4 refill schnapps wine ale m5 tea s3 beads", "ember": "pyre w3 w8 ember",
	"frost": "nights winter frost w4 w9 y5 y3 f6 hour", "paper": "map quests xp half n5 quality road subtitles letter sheet roses wanted", "pelt": "hide fox hare wolf blackfox paw", "blood": "heart r6 r9 blood r5 apples", "stone": "cairn spring peak ore whetstone f4 f2", "wax": "candle candles new tapers wafers xrose",
}
static var _of := {}


## The material of an icon, or nothing for a plain sign. What he can carry is not pressed but painted, in assets/goods.
static func made(id: String) -> String:
	if _of.is_empty():
		for m: String in MADE:
			for i: String in MADE[m].split(" "):
				_of[i] = m
		for f in ResourceLoader.list_directory("res://assets/goods"):
			if f.ends_with(".png"):
				_of[f.get_basename()] = "paint"
	return _of.get(id, "")


## Puts the finished pictures in the place of the white ones.
static func run(icons: Dictionary) -> void:
	var p := Press.new()
	p._icons = icons
	(Engine.get_main_loop() as SceneTree).root.add_child(p)


var _icons := {}


func _ready() -> void:
	size = Vector2i(ACROSS, ceili(_icons.size() / float(ACROSS))) * CELL
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var looks := {}
	var n := 0
	for id: String in _icons:
		var m := made(id)
		if not looks.has(m):
			looks[m] = Mats.shader("icon_" + m)
		var t := TextureRect.new()
		t.texture = load("res://assets/icons/%s.png" % id)
		t.position = Vector2(n % ACROSS, n / ACROSS) * CELL
		t.material = looks[m]
		add_child(t)
		n += 1
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var sheet := get_texture().get_image()
	n = 0
	for id: String in _icons:
		var one := sheet.get_region(Rect2i(n % ACROSS * CELL, n / ACROSS * CELL, CELL, CELL))
		one.generate_mipmaps()
		(_icons[id] as ImageTexture).set_image(one)
		n += 1
	queue_free()
