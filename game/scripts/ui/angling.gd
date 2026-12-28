class_name Angling
extends Control
## Fishing through a hole in the ice: wait, strike when the float goes under, and bring it up without breaking the line.
## Runs over the game while the player kneels at the hole.

signal done(fish: String)

## how: how likely at a hole in the valley, pull: how hard it fights, deep: from how far down it comes, metres, kg: from the smallest to the largest.
const FISH := {
	"char": {"how": 34.0, "kg": [0.2, 2.6], "pull": 0.36, "deep": 7.0}, "trout": {"how": 26.0, "kg": [0.3, 6.5], "pull": 0.52, "deep": 6.0}, "whitefish": {"how": 24.0, "kg": [0.2, 1.8], "pull": 0.30, "deep": 9.0},
	"burbot": {"how": 12.0, "kg": [0.4, 4.2], "pull": 0.42, "deep": 12.0}, "pike": {"how": 7.0, "kg": [1.5, 17.0], "pull": 0.80, "deep": 8.0}, "waller": {"how": 1.2, "kg": [38.0, 96.0], "pull": 0.98, "deep": 15.0},
	"perch": {"how": 0.0, "kg": [0.1, 2.1], "pull": 0.34, "deep": 6.0}, "grayling": {"how": 0.0, "kg": [0.2, 1.9], "pull": 0.46, "deep": 5.0}, "zander": {"how": 0.0, "kg": [0.8, 9.0], "pull": 0.66, "deep": 10.0},
	"eel": {"how": 0.0, "kg": [0.3, 3.4], "pull": 0.58, "deep": 11.0}, "huchen": {"how": 0.0, "kg": [6.0, 34.0], "pull": 0.92, "deep": 12.0},
}
## What swims in each water; the first is the lake of Kaltental, where FISH says it.
const WATERS := [{}, {"perch": 34.0, "whitefish": 26.0, "eel": 18.0, "pike": 14.0, "burbot": 8.0}, {"zander": 26.0, "perch": 30.0, "whitefish": 20.0, "pike": 10.0, "eel": 14.0},
	{"char": 30.0, "grayling": 34.0, "trout": 26.0, "huchen": 3.0, "burbot": 7.0}, {"char": 52.0, "burbot": 26.0, "trout": 18.0, "huchen": 4.0}, {"grayling": 24.0, "perch": 26.0, "zander": 14.0, "pike": 12.0, "eel": 20.0, "waller": 1.6},
	{"whitefish": 34.0, "char": 22.0, "trout": 20.0, "pike": 12.0, "burbot": 12.0}, {"perch": 30.0, "pike": 18.0, "eel": 26.0, "zander": 16.0, "waller": 2.0}, {"trout": 32.0, "grayling": 28.0, "char": 22.0, "burbot": 16.0},
	{"zander": 28.0, "whitefish": 24.0, "perch": 26.0, "pike": 16.0}, {"eel": 40.0, "pike": 22.0, "perch": 26.0, "waller": 2.4}, {"char": 38.0, "grayling": 30.0, "huchen": 5.0, "trout": 24.0}]
const GREAT := ["pike", "waller", "zander", "huchen"]

var player: Player
var hole := Vector3.ZERO
var water := 0
var state := "wait"
var fish := ""
var given_up := false
var deep := 0.0
var strain := 0.0
var _t := 0.0
var _bite := 5.0
var _nibble := 2.0
var _dip := 0.0
var _pull := 0.0
var _slack := 0.0
var _full := 1.0
var _float := Node3D.new()
var _line := MeshInstance3D.new()
var _words := ""
var _shown := 0.0


## What takes the hook. Those who know the deep hole wake the old ones.
static func draw_fish(luck := -1.0, water_ := 0) -> String:
	var sum := 0.0
	var how := {}
	for f: String in FISH:
		how[f] = (FISH[f].how if water_ == 0 else float(WATERS[water_].get(f, 0.0))) * ((6.0 if FISH[f].how < 8.0 and water_ == 0 else 2.5) if f in GREAT and Game.has("f6") else 1.0)
		sum += how[f]
	var k := (randf() if luck < 0.0 else luck) * sum
	for f: String in FISH:
		k -= how[f]
		if k < 0.0:
			return f
	return "char"


## How heavy this one is: small ones are many, large ones few.
static func weigh(f: String) -> float:
	var kg: Array = FISH[f].kg
	return snappedf(kg[0] * pow(kg[1] / kg[0], pow(randf(), 1.7)), 0.01)


## One moment of the fight: [depth, strain] after it.
static func fight(depth: float, strain_: float, pull: float, reel: bool, dt: float) -> Array:
	if reel:
		return [depth - 1.75 * (1.0 - pull * 0.75) * dt, strain_ + (0.16 + pull * 1.05) * (0.72 if Game.has("f4") else 1.0) * dt]
	return [depth + pull * 1.0 * dt, strain_ - 0.85 * dt]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_bite = randf_range(4.0, 11.0) * (0.5 if Game.has("f1") else 1.0) * (0.5 if Nights.on(1) else 1.0) * (0.75 if Atmosphere.today() == "snow" else 1.0)
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.022
	s.height = 0.06
	m.mesh = s
	m.material_override = Mats.shader("cork")
	_float.add_child(m)
	player.get_parent().add_child(_float)
	_line.mesh = ImmediateMesh.new()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.material_override = Mats.shader("line")
	player.get_parent().add_child(_line)
	_say_words("Wait for the float to go under")


func _exit_tree() -> void:
	_float.queue_free()
	_line.queue_free()


func _say_words(s: String) -> void:
	_words = s
	_shown = 0.0


func _process(dt: float) -> void:
	_t += dt
	_shown += dt
	var hit: bool = Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("light") or player.bot.get("light", false) and state == "bite"
	if state != "over" and (Input.is_action_just_pressed("dodge") or Input.is_action_just_pressed("heavy")):
		given_up = true
		_end("")
		return
	_dip = move_toward(_dip, 0.0, dt * 2.0)
	match state:
		"wait":
			_nibble -= dt
			if _nibble < 0.0:
				_nibble = randf_range(1.2, 3.5)
				_dip = 0.35
				Sound.play_at("drip", _float, -14.0, 1.3)
			if hit and _t > 0.6:
				_bite += 3.0
				_say_words("Too soon. It was only looking")
			elif _t > _bite:
				state = "bite"
				_t = 0.0
				fish = draw_fish(-1.0, water)
				Sound.play_at("drip", _float, -2.0, 0.6)
				_say_words("Now!")
		"bite":
			_dip = 1.0
			if hit:
				state = "fight"
				_t = 0.0
				_full = FISH[fish].deep
				deep = _full
				strain = 0.3
				_say_words("Hold to pull, let go when it runs")
			elif _t > (1.5 if Game.has("f2") else 0.95):
				state = "wait"
				_t = 0.0
				_bite = randf_range(3.0, 8.0)
				_say_words("Gone, and the bait with it")
		"fight":
			var hard: float = FISH[fish].pull
			# It runs, and tires, and runs again
			var run := smoothstep(0.15, 0.75, sin(_t * 1.35 + sin(_t * 0.53) * 1.7) * 0.5 + 0.5)
			_pull = lerpf(_pull, hard * (0.22 + 0.78 * run) * (1.0 if deep > 2.0 else 0.8), 1.0 - exp(-6.0 * dt))
			var reel := player.held("light") or player.held("interact")
			var now := fight(deep, strain, _pull, reel, dt)
			deep = minf(now[0], _full + 4.0)
			strain = maxf(now[1], 0.0)
			_dip = 0.6 + 0.4 * _pull
			_slack = _slack + dt if strain <= 0.0 else 0.0
			if strain >= 1.0:
				Sound.play("snip", -4.0, 1.5)
				_end("", "The line breaks")
			elif _slack > 2.6:
				_end("", "It has spat out the hook")
			elif deep <= 0.0:
				_end(fish)
	_place()
	queue_redraw()


func _end(what: String, why := "") -> void:
	if state == "over":
		return
	state = "over"
	if why != "":
		_say_words(why)
	if what != "":
		Fx.snow(player, hole, 12, 0.5)
		Sound.play_at("splash", player, -4.0)
	get_tree().create_timer(1.1 if why != "" else 0.1).timeout.connect(func() -> void: done.emit(what))


func _place() -> void:
	var bob := sin(_t * 2.1) * 0.004
	_float.global_position = hole + Vector3(sin(_t * 0.7) * 0.02, bob - _dip * 0.09, cos(_t * 0.9) * 0.02)
	_float.rotation = Vector3(sin(_t * 1.3) * 0.12 + _dip * 0.4, 0, cos(_t) * 0.1)
	var a := player.person.bone_position("hand_r")
	var b := _float.global_position + Vector3.UP * 0.02
	var sag := 0.10 * (1.0 - clampf(strain * 2.0, 0.0, 1.0)) if state == "fight" else 0.08
	var m := _line.mesh as ImmediateMesh
	m.clear_surfaces()
	m.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:
		var k := i / 12.0
		m.surface_add_vertex(a.lerp(b, k) - Vector3.UP * sin(k * PI) * sag)
	m.surface_end()


func _draw() -> void:
	var c := Vector2(size.x / 2.0, size.y - 250.0)
	var f := Look.font("text")
	draw_texture_rect(Look.soft(), Rect2(c + Vector2(-520, -90), Vector2(1040, 320)), false, Color(0, 0, 0, 0.85))
	draw_string(f, c + Vector2(-400, 0), _words, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, Color(Look.BONE, clampf(_shown * 4.0, 0.0, 1.0)))
	if state == "fight":
		var w := 420.0
		var at := c + Vector2(-w / 2, 34)
		for q: Array in [["Line", strain, Look.BRASS.lerp(Color("e0402f"), smoothstep(0.55, 0.9, strain))], ["Fish", clampf(1.0 - deep / _full, 0.0, 1.0), Look.FROST]]:
			draw_string(f, at + Vector2(-96, 11), q[0], HORIZONTAL_ALIGNMENT_RIGHT, 84, 22, Look.BONE)
			draw_rect(Rect2(at, Vector2(w, 9)), Color(0.02, 0.02, 0.025, 0.8))
			draw_rect(Rect2(at, Vector2(w * minf(q[1], 1.0), 9)), q[2])
			draw_rect(Rect2(at, Vector2(w, 9)), Color(Look.BONE, 0.3), false, 1.0)
			at.y += 26
		draw_string(f, c + Vector2(-400, 118), "%d m down" % ceili(maxf(deep, 0.0)), HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Look.BONE)
	var x := c.x - 150
	for q: Array in [["light", "Strike, pull"], ["dodge", "Give up"]]:
		var k := Look.key(q[0])
		var wide := Look.key_width(k, 28.0)
		Look.draw_key(self, k, Vector2(x + wide / 2, c.y + 150), 28.0)
		draw_string(f, Vector2(x + wide + 10, c.y + 157), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Look.BONE)
		x += wide + 170
