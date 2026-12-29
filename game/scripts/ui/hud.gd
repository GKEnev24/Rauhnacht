class_name Hud
extends CanvasLayer
## Everything drawn over play. The screen is divided into fixed zones so no two elements can meet:
## top left the objective and below it what is taught, top middle compass or boss, top right experience, centre banners,
## lower middle subtitles over the carved bar with life, breath and powers, bottom left what is gained, bottom right what can be done here.

const PIP := {"home": "house", "stop": "wheel", "yard": "horseshoe", "nook": "pipe", "ask": "subtitles", "herb": "juniper", "fir": "fir", "shrine": "bell", "camp": "camp", "hunt": "board", "name": "names", "cross": "cross", "seam": "ore", "chest": "chest", "trouble": "voice", "smith": "sfx", "talk": "subtitles", "hole": "fisher", "beast": "hunter", "task": "quests", "wagon": "letter", "trail": "paw", "rink": "stock", "butts": "target", "ride": "horseshoe", "run": "sledge", "bout": "fist", "gate": "horseshoe",
	"lantern": "lamp", "cache": "dig", "cart": "wheel", "snare": "snare", "robbers": "camp", "cairn": "cairn", "well": "spring", "logs": "log", "feeder": "hayrack", "view": "peak"}

## A choice is put to the player: whatever hurries must stop.
signal asked

## How far the key that skips a scene has been held down, 0 to 1.
var skipping := 0.0
var player: Player
var goal := Vector3.INF
## Whom the compass leads to, if it leads to somebody who is about: the mark walks along with them.
var lead_on: Actor
## What the compass follows (see Track.aim), the end of the next stretch of the way there, and how far it is from there on.
var aim := []
var lead := Vector3.INF
var _rest := 0.0
var _way_to := Vector3.INF
var _strayed := 0.0
var _steer_t := 0.0
var _follow := VBoxContainer.new()
var _followed := ""
## He follows nothing: no goal and no task is shown.
var _roams := false
var marks: Array = []
var boss: Foe
## How close the Perchten are to seeing a man under the mask: 0 to 1, or below 0 when it does not matter.
var doubt := -1.0
var _paint := Control.new()
var _over := Control.new()
var _shade := ColorRect.new()
var _mat := Mats.shader("wound")
var _objective := VBoxContainer.new()
var _gains := VBoxContainer.new()
var _prompt := HBoxContainer.new()
var _prompt_text := ""
var _subs := VBoxContainer.new()
var _subs_tween: Tween
var _speaker: Label
var _line: Label
var _line_size := 33
var _banner := VBoxContainer.new()
## Where the title of a little film stands, and whether one is on.
const LOW := 690.0
var _low := false
var _tip := VBoxContainer.new()
var _skip := MarginContainer.new()
var _black := ColorRect.new()
var _fades := 0
var _cover := ColorRect.new()
var _cover_tween: Tween
var _choice := CenterContainer.new()
var _task := ""
var _ghost := 100.0
var _boss_ghost := 1.0
var _hurt := 0.0
var _bars := 0.0
var _cine := false
## Level and the way to the next one, as the ring shows it: 6.5 is half way from six to seven.
var _ring := 1.0
var _earned := 0
var _earned_t := 0.0
var _risen := 0.0
var _calm := 0.0
var _near := 1.0
var _had := []
var _blows: Array = []
var _refused := {}
var _ready_was := {}
var _pulse := {}
var _was := VBoxContainer.new()
var _tick := 0.0
var _sought := 0.0
## How near he has come to the goal, and how long he has not come nearer.
var _nearest := INF
var _astray := 0.0
var _aim := Vector3.INF
var _vitals := 1.0


func _ready() -> void:
	layer = 5
	_shade.material = _mat
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.fill(_shade))
	for c: Control in [_paint, _over]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(Look.fill(c))
	_paint.draw.connect(_draw_play)
	var small := Minimap.new()
	small.hud = self
	add_child(small)
	move_child(small, _paint.get_index())
	_over.draw.connect(_draw_bars)
	_place(_objective, Vector2(0, 0), Vector2(64, 46), Vector2(410, 200))
	_objective.add_theme_constant_override("separation", 4)
	_place(_follow, Vector2(0, 0), Vector2(64, 120), Vector2(410, 100))
	_place(_was, Vector2(0, 0), Vector2(64, 46), Vector2(410, 200))
	_place(_gains, Vector2(0, 1), Vector2(100, -440), Vector2(360, 340))
	_gains.alignment = BoxContainer.ALIGNMENT_END
	_gains.add_theme_constant_override("separation", 8)
	_place(_banner, Vector2(0.5, 0), Vector2(-400, 230), Vector2(800, 230))
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_place(_tip, Vector2(0, 0), Vector2(52, 200), Vector2(500, 40))
	_place(_prompt, Vector2(1, 1), Vector2(-864, -164), Vector2(800, 54))
	_prompt.alignment = BoxContainer.ALIGNMENT_END
	_place(_subs, Vector2(0.5, 1), Vector2(-490, -340), Vector2(980, 228))
	_subs.alignment = BoxContainer.ALIGNMENT_END
	_subs.add_theme_constant_override("separation", 0)
	_speaker = Look.label("", 26, Look.BRASS.lightened(0.25), "caps", 600)
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line = Look.para("", 33)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_theme_constant_override("line_spacing", -2)
	for l: Label in [_speaker, _line]:
		l.add_theme_constant_override("shadow_outline_size", 12)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subs.add_child(_speaker)
	_subs.add_child(_line)
	_subs.modulate.a = 0.0
	_place(_skip, Vector2(1, 1), Vector2(-420, -62), Vector2(370, 44))
	var hint := Look.hint("skip", "Skip. Hold to skip the scene", 21)
	hint.alignment = BoxContainer.ALIGNMENT_END
	_skip.add_child(hint)
	_skip.draw.connect(func() -> void:
		if skipping > 0.0:
			_skip.draw_rect(Rect2(0, _skip.size.y + 4, _skip.size.x, 3), Color(Look.BONE, 0.15))
			_skip.draw_rect(Rect2(0, _skip.size.y + 4, _skip.size.x * skipping, 3), Look.BRASS))
	_skip.visible = false
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.fill(_black))
	move_child(_subs, -1)
	_cover.color = Color.BLACK
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.modulate.a = 0.0
	add_child(Look.fill(_cover))
	add_child(Look.fill(_choice))
	_choice.visible = false
	_choice.draw.connect(func() -> void: _choice.draw_rect(Rect2(Vector2.ZERO, _choice.size), Color(0, 0, 0, 0.5)))
	Game.gained.connect(_on_gain)


func _place(c: Control, anchor: Vector2, at: Vector2, size: Vector2) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = at.x
	c.offset_top = at.y
	c.offset_right = at.x + size.x
	c.offset_bottom = at.y + size.y


func watch(p: Player) -> void:
	player = p
	_ghost = p.hp
	p.damaged.connect(func(n: float) -> void:
		_hurt = clampf(0.35 + n * 0.02, 0.0, 1.0)
		if p.struck != Vector3.INF:
			_blows.append([p.struck, 1.0])
			p.struck = Vector3.INF)
	p.refused.connect(func(action: String) -> void: _refused[action] = 1.0)
	p.sought.connect(func() -> void:
		if lead != Vector3.INF:
			p.look_toward(lead)
			_sought = 1.0
			_astray = minf(_astray, 0.0))
	_ring = _reached()


## The way is told in stretches: the mark stands at the end of the next one, and moves on when he has come there.
func _steer(dt: float) -> void:
	if is_instance_valid(lead_on) and _rest <= 0.0 and lead != Vector3.INF:
		lead = lead_on.global_position
	_steer_t -= dt
	if _steer_t > 0.0 or player == null or not is_instance_valid(player):
		return
	_steer_t = 0.3
	var story: Director = get_tree().get_first_node_in_group("director")
	if story == null or story.main == null:
		aim = [goal, "", "story", Color("e0402f")]
		lead = goal
		return
	aim = Track.aim(story)
	_roams = Track.roams(story)
	_objective.visible = not _roams
	_was.visible = not _roams
	lead_on = aim[4] if aim.size() > 4 else null
	_show_followed(aim[1])
	var to: Vector3 = aim[0]
	var p := player.global_position
	if to == Vector3.INF or to.y < -50.0 or p.y < -50.0 or story.inside != "" or story.chasing or maxf(absf(to.x), absf(to.z)) < Terrain.HALF and maxf(absf(p.x), absf(p.z)) < Terrain.HALF:
		# Under a roof and in the valley he goes straight for it; from inside a house no way leads to what is outside
		lead = Vector3.INF if p.y < -50.0 and to.y > -50.0 else to
		_way_to = Vector3.INF
		_rest = 0.0
		return
	var d := Vector2(lead.x - p.x, lead.z - p.z).length()
	if _way_to != Vector3.INF and to.distance_to(_way_to) < 40.0 and d < _strayed and (d > 32.0 or _rest <= 0.0):
		if _rest <= 0.0:
			lead = to
		return
	_way_to = to
	var way := Track.way(story, p, to)
	var end := Track.stage(way)
	_rest = maxf(Track.length(way) - Vector2(end.x - p.x, end.y - p.z).length(), 0.0) if end != way[-1] else 0.0
	lead = to if _rest <= 0.0 else story.valley.terrain.ground(Vector3(end.x, 0, end.y))
	_strayed = Vector2(lead.x - p.x, lead.z - p.z).length() + 140.0


## What he follows beside the story stands under it.
func _show_followed(text: String) -> void:
	if text == _followed:
		return
	_followed = text
	for c in _follow.get_children():
		c.queue_free()
	if text != "":
		var l := Look.para(text, 25, Color("e8d9a8"))
		l.custom_minimum_size.x = 400
		_follow.add_child(l)


## Whoever has wandered long without coming nearer is told once in a while how to find the way.
func _guide(dt: float) -> void:
	_sought = move_toward(_sought, 0.0, dt / 1.4)
	if _vitals < 1.0 or lead == Vector3.INF or _calm < 1.0:
		return
	var d := player.global_position.distance_to(lead)
	if lead.distance_to(_aim) > 6.0 or d < _nearest - 5.0:
		_aim = lead
		_nearest = d
		_astray = minf(_astray, 0.0)
	_astray += dt
	if _astray > 50.0 and d > 20.0 and _tip.get_child_count() == 0:
		_astray = -240.0
		tip("lock", "Look toward your goal", 7.0)


## Shown the first time there is a choice of enemies.
func _teach() -> void:
	if not Game.flag("softly") and _calm > 1.0 and player.control and not player.unarmed and _tip.get_child_count() == 0 and get_tree().get_nodes_in_group("fighters").any(func(f: Fighter) -> bool: return f is Foe and (f as Foe).unaware() and f.visible and player.flat_to(f) < 32.0):
		Game.set_flag("softly")
		tip("sneak", ("Push gently to walk softly." if Game.gamepad else "Hold to walk softly.") + " Strike from behind before they notice you", 9.0)
	if player.lock and not Game.flag("switched") and get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.team != 0 and f.alive() and f.visible and player.flat_to(f) < 16.0).size() > 1 and _tip.get_child_count() == 0:
		Game.set_flag("switched")
		tip("lock", "Locked on. Flick the %s sideways to change enemy" % ("right stick" if Game.gamepad else "mouse"), 6.0)


## The level, and how much of the next one is earned.
func _reached() -> float:
	return Game.state.level + minf(float(Game.state.xp) / Game.xp_needed(), 0.999)


## A fight, a wound or a lesson: whatever the bars and powers are needed for. A quiet walk does without them.
func _needed() -> bool:
	var has := [player.wrath, player.flasks, Game.state.abilities.size()]
	var changed := has != _had
	_had = has
	if player.small:
		return false
	if player.stamina < player.max_stamina() - 1.0 or player.mount and player.mount.body:
		return true
	if changed or player.run_only or player.hp < player.max_hp - 0.5 or player.lock or doubt >= 0.0 or _tip.get_child_count() > 0 or not _refused.is_empty() or boss and is_instance_valid(boss) and boss.alive():
		return true
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Foe
		if f and f.team != 0 and f.awake and f.alive() and f.visible and player.flat_to(f) < 30.0:
			return true
	return false


func _count(dt: float) -> void:
	_calm = 0.0 if _needed() else _calm + dt
	_guide(dt)
	_teach()
	_near = move_toward(_near, 1.0 if _calm < 7.0 else 0.0, dt * (4.0 if _calm < 7.0 else 0.8))
	_tick = move_toward(_tick, 0.0, dt / 1.2)
	for b: Array in _blows:
		b[1] -= dt / 1.1
	_blows = _blows.filter(func(b: Array) -> bool: return b[1] > 0.0)
	for d: Dictionary in [_refused, _pulse]:
		for k: String in d.keys():
			d[k] -= dt * 2.0
			if d[k] <= 0.0:
				d.erase(k)
	# What was earned while words were spoken is shown when they are over
	if _vitals < 1.0:
		return
	var to := _reached()
	if _ring > to:
		_ring = to
	elif _ring < to:
		var before := int(_ring)
		_ring = minf(_ring + maxf(0.3, (to - _ring) * 1.6) * dt, to)
		_earned_t = maxf(_earned_t, 1.5)
		if int(_ring) > before:
			_risen = 6.0
			Sound.play("level", -4.0)
	_risen = maxf(_risen - dt, 0.0)
	_earned_t = maxf(_earned_t - dt, 0.0)
	if _earned_t <= 0.0:
		_earned = 0


func _process(dt: float) -> void:
	_steer(dt)
	_hurt = move_toward(_hurt, 0.0, dt * 1.6)
	_bars = move_toward(_bars, 1.0 if _cine else 0.0, dt * 2.2)
	_vitals = move_toward(_vitals, 0.0 if _cine else 1.0, dt * 3.0)
	for c: Control in [_objective, _follow, _was, _gains, _prompt, _tip]:
		c.modulate.a = _vitals
	if player and is_instance_valid(player):
		_count(dt)
		# Above the small map, if he wants one
		var up := 300.0 if Game.settings.small_map else 0.0
		_gains.offset_top = -440.0 - up
		_gains.offset_bottom = -100.0 - up
		_tip.offset_top = maxf(190.0, 74.0 + (_objective.get_combined_minimum_size().y if _objective.visible else 0.0) + (_follow.get_combined_minimum_size().y + 18.0 if _followed != "" else 0.0))
		_ghost = move_toward(_ghost, player.hp, dt * 45.0) if _ghost > player.hp else player.hp
		_mat.set_shader_parameter("low", clampf(1.0 - player.hp / (player.max_hp * 0.35), 0.0, 1.0) if player.alive() and not _cine else 0.0)
		_mat.set_shader_parameter("hour", clampf(player.hour, 0.0, 1.0))
	_mat.set_shader_parameter("hurt", _hurt)
	_skip.queue_redraw()
	_paint.queue_redraw()
	_over.queue_redraw()


func _draw_bars() -> void:
	var s := _over.size
	var h := s.y * 0.105 * smoothstep(0.0, 1.0, _bars)
	if h > 0.5:
		_over.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
		_over.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)


func _bar(at: Vector2, w: float, h: float, k: float, color: Color, ghost := -1.0) -> void:
	var a := _vitals
	var frame := Rect2(at - Vector2(3, 3), Vector2(w + 6, h + 6))
	_paint.draw_rect(frame, Color(0.02, 0.02, 0.025, 0.74 * a))
	if h > 7.0:
		_paint.draw_rect(frame.grow(2), Color(0.05, 0.03, 0.015, a), false, 5.0)
		_paint.draw_rect(frame.grow(2), Color(0.60, 0.42, 0.17, a), false, 3.0)
		_paint.draw_line(frame.position + Vector2(-2, -3), frame.position + Vector2(frame.size.x + 2, -3), Color(0.95, 0.78, 0.45, 0.8 * a), 1.0)
	if ghost > k:
		_paint.draw_rect(Rect2(at, Vector2(w * clampf(ghost, 0, 1), h)), Color(0.85, 0.72, 0.5, 0.65 * a))
	var f := w * clampf(k, 0, 1)
	if f > 0.5:
		var dark := Color(color.darkened(0.45), a)
		var lit := Color(color.lightened(0.10), a)
		_paint.draw_polygon(PackedVector2Array([at, at + Vector2(f, 0), at + Vector2(f, h), at + Vector2(0, h)]), PackedColorArray([dark, lit, Color(color.darkened(0.15), a), dark]))
		_paint.draw_rect(Rect2(at, Vector2(f, maxf(h * 0.22, 1.0))), Color(1, 1, 1, 0.14 * a))


## How far the shade along the upper edge reaches down.
const BROW := 170.0


## Darkens the picture softly behind something that must be read.
func _behind(r: Rect2, a: float, wide := 0.35, high := 0.9) -> void:
	a *= lerpf(0.7, 1.0, smoothstep(0.5, 1.25, r.end.y / BROW))
	if a > 0.01 and r.size.x > 1.0:
		_paint.draw_texture_rect(Look.soft(), r.grow_individual(r.size.x * wide, r.size.y * high, r.size.x * wide, r.size.y * high), false, Color(1, 1, 1, a))


func _behind_words() -> void:
	for box: Control in [_objective, _follow, _prompt]:
		for c: Control in box.get_children() if box.visible else []:
			if not c.is_queued_for_deletion():
				_behind(c.get_global_rect(), c.modulate.a * _vitals * (1.0 if box == _prompt else 0.8), 0.25, 0.8)
	for c: Control in _answers.get_children():
		if not c.is_queued_for_deletion():
			# The row is as wide as its box, the words stand at its right end
			_behind((c.get_child(0) as Control).get_global_rect().merge((c.get_child(-1) as Control).get_global_rect()), _vitals, 0.2, 0.55)
	for l: Label in _gains.get_children():
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		var r := l.get_global_rect()
		_behind(Rect2(r.position.x - 40.0, r.position.y, w + 40.0, r.size.y), l.modulate.a * _vitals * 0.8, 0.25, 0.6)
		if l.has_meta("icon"):
			Look.sign(_paint, l.get_meta("icon"), Vector2(r.position.x - 24.0, r.get_center().y), 17.0, Color(Look.BONE, l.modulate.a * _vitals))
	for c: Control in _banner.get_children():
		if c is Label and not c.is_queued_for_deletion():
			var w: float = c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			var r := c.get_global_rect()
			w = minf(w, r.size.x)
			_behind(Rect2(r.get_center().x - w / 2, r.position.y, w, r.size.y), c.modulate.a * (0.6 if c.autowrap_mode == TextServer.AUTOWRAP_OFF else 0.95), 0.25, 0.8)
	if _subs.modulate.a > 0.01 and _line.text != "":
		var r := _line.get_global_rect()
		var w := minf(_line.get_theme_font("font").get_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _line_size).x, r.size.x)
		_behind(Rect2(r.get_center().x - w / 2, r.position.y, w, r.size.y), _subs.modulate.a * 0.85, 0.12, 0.75)
		var n := _speaker.get_global_rect()
		_behind(Rect2(n.get_center().x - 90, n.position.y, 180, n.size.y), _subs.modulate.a * 0.7, 0.3, 0.5)


func _text(at: Vector2, s: String, size: int, color: Color, kind := "text", align := 0) -> void:
	var f := Look.font(kind, 550)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5 * align, 0)
	_paint.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.8 * color.a))
	_paint.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_play() -> void:
	_paint.draw_texture_rect(Look.brow(), Rect2(0, 0, _paint.size.x, BROW), false, Color(1, 1, 1, 0.35 * _vitals))
	_behind_words()
	if player == null or not is_instance_valid(player) or _vitals <= 0.01:
		return
	var s := _paint.size
	var a := _vitals
	if _roams:
		pass
	elif _tick > 0.0:
		_pin(Vector2(40, 66), 16.0, "done", Color("e6b83a"), a * minf(_tick * 3.0, 1.0), Look.INKED)
	elif _task != "" and _objective.get_child_count() > 0:
		_pin(Vector2(40, 66), 16.0, "story", RED, a * _objective.get_child(-1).modulate.a)
	if _followed != "":
		_follow.position.y = 46.0 + maxf(_objective.get_combined_minimum_size().y, 30.0) + 18.0
		_pin(Vector2(40, _follow.position.y + 17.0), 15.0, aim[2], GOLD, a, Look.INKED)
	_draw_ring(Vector2(s.x - 100, 82), a * _earning())
	_draw_blows(s / 2.0, a)
	if player.state == "aim":
		_draw_sight(s / 2.0)
	if Game.state.points > 0 and _calm > 0.5 and _risen <= 0.0 and not player.run_only:
		var at := Vector2(64, s.y - 56)
		var k := a * minf(_calm - 0.5, 1.0)
		var words := "%d skill points" % Game.state.points if Game.state.points > 1 else "One skill point"
		var wide := Look.key_width(Look.key("skills"), 27.0)
		_behind(Rect2(at + Vector2(-30, -14), Vector2(200 + wide, 28)), k * 0.7, 0.2, 0.7)
		Look.sign(_paint, "points", at + Vector2(-22, 0), 11.0, Color(Look.BRASS, k))
		Look.draw_key(_paint, Look.key("skills"), at + Vector2(wide / 2, 0), 27.0, k)
		_text(at + Vector2(wide + 12, 7), words, 22, Color(Look.BONE, 0.85 * k))
	# Bars and powers step back when nothing calls for them
	_vitals = a * _near
	if _vitals > 0.01:
		_draw_vitals(s)
	_vitals = a
	if boss and is_instance_valid(boss) and boss.alive():
		_draw_boss(s)
	else:
		_boss_ghost = 1.0
		_draw_compass(s)
	if doubt >= 0.0:
		_text(Vector2(s.x / 2, 154), "Suspicion", 24, Color(Look.BONE, 0.55 + 0.45 * doubt), "caps", 1)
		_bar(Vector2(s.x / 2 - 170, 166), 340, 9, doubt, Color("b9ad8c").lerp(Color("d0261a"), doubt))
	_draw_world(s, a)


const RED := Color(0.72, 0.09, 0.07)
const BLUE := Color(0.13, 0.24, 0.52)
const GOLD := Color(0.95, 0.70, 0.20)
## The openings of the carved bar (tools/make_carving.py), measured from its corner.
const BAR := Vector2(430, 74)
const HAND := Rect2(7, 25, 42, 42)
const SLIP := Rect2(58, 25, 60, 22)
const LIFE := Rect2(127, 25, 245, 22)
const WIND := Rect2(58, 55, 314, 11)
const DRINK := Rect2(381, 25, 42, 42)


func _pin(at: Vector2, r: float, id: String, field: Color, a: float, sign_ := Look.BONE) -> void:
	Look.pin(_paint, at, r, id, Color(field, a), Color(sign_, a))


## Fills one opening of the bar as far as k; ghost is what was lost a moment ago.
func _pour(o: Vector2, r: Rect2, id: String, k: float, a: float, ghost := 0.0) -> void:
	r.position += o
	if ghost > k:
		_paint.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ghost, 0, 1), r.size.y)), Color(0.85, 0.72, 0.5, 0.75 * a))
	var w := r.size.x * clampf(k, 0, 1)
	if w > 0.5:
		var t := Look.piece("fill_" + id)
		_paint.draw_texture_rect_region(t, Rect2(r.position, Vector2(w, r.size.y)), Rect2(0, 0, minf(w, t.get_width()), t.get_height()), Color(1, 1, 1, a))


## One carved bar: what he holds, wrath or the breath of his horse, life, breath, and the flask. Beside it on the left what works in
## him, on the right what he can do.
func _draw_vitals(s: Vector2) -> void:
	var a := _vitals
	var o := Vector2(roundf(s.x / 2.0 - BAR.x / 2.0), s.y - 22.0 - BAR.y)
	_paint.draw_rect(Rect2(o + Vector2(3, 21), Vector2(BAR.x - 6, BAR.y - 24)), Color(0.035, 0.028, 0.024, 0.94 * a))
	var hold := "fist" if player.unarmed or player.small else ("axe_%d" % Game.state.axe if Game.state.weapon == "axe" else String(Game.state.weapon))
	for r: Rect2 in [HAND, DRINK]:
		_paint.draw_rect(Rect2(o + r.position, r.size), Color(0.10, 0.17, 0.31, a) if r == HAND and not player.stowed or r == DRINK and player.flasks > 0 else Color(0.12, 0.115, 0.11, a))
	Look.sign(_paint, hold, o + HAND.get_center(), 18.0, Color(Look.BONE, a * (0.5 if player.stowed else 1.0)))
	Look.sign(_paint, "flask", o + DRINK.get_center(), 18.0, Color(Look.BONE, a * (1.0 if player.flasks > 0 else 0.35)))
	var ridden: bool = player.mount and player.mount.body
	if ridden:
		_pour(o, SLIP, "mare" if not player.mount.blown else "life", player.mount.wind, a)
	elif not Game.state.abilities.is_empty():
		_pour(o, SLIP, "wrath", player.wrath / 100.0, a)
	else:
		_paint.draw_texture_rect(Look.piece("fill_none"), Rect2(o + SLIP.position, SLIP.size), false, Color(1, 1, 1, a))
	_pour(o, LIFE, "life", player.hp / player.max_hp, a, _ghost / player.max_hp)
	_pour(o, WIND, "wind", player.stamina / player.max_stamina(), a)
	for k: String in _refused:
		var r := DRINK if k == "heal" else SLIP
		_paint.draw_rect(Rect2(o + r.position, r.size), Color(0.85, 0.12, 0.08, 0.65 * a * _refused[k]))
	_paint.draw_texture_rect(Look.piece("bar"), Rect2(o, BAR), false, Color(1, 1, 1, a))
	var f := Look.font("text", 600)
	var n := o + DRINK.end - Vector2(27, 5)
	_paint.draw_string_outline(f, n, str(player.flasks), HORIZONTAL_ALIGNMENT_RIGHT, 24, 21, 6, Color(0, 0, 0, a))
	_paint.draw_string(f, n, str(player.flasks), HORIZONTAL_ALIGNMENT_RIGHT, 24, 21, Color(Look.BONE, a))
	Look.draw_key(_paint, Look.key("heal"), o + Vector2(DRINK.get_center().x, BAR.y + 4), 24.0, a)
	# What he ate and drank, each in a ring that runs out
	var m := o + Vector2(-34, 46)
	for kind: String in Game.state.meal:
		var e: Array = Game.state.meal[kind]
		var left := clampf(e[1] / (Rules.LASTS * (2.0 if Game.has("m3") else 1.0)), 0.01, 1.0)
		_paint.draw_texture_rect(Look.piece("medal_gold"), Rect2(m - Vector2(23, 23), Vector2(46, 46)), false, Color(1, 1, 1, a))
		_spent(m, 20.0, 1.0 - left, a)
		Look.sign(_paint, e[0], m, 13.0, Color(Look.BONE, a))
		m.x -= 54
	var x := o.x + BAR.x + 44.0
	for i in Rules.ABILITY_ORDER.size():
		var id: String = Rules.ABILITY_ORDER[i]
		if id in Game.state.abilities:
			var c := Rules.cost(id)
			var wait: float = player.tired.get(id, 0.0)
			_round(Vector2(x, o.y + 46.0), 26, id, "ability_%d" % (i + 1), player.wrath >= c and wait <= 0.0, 1.0 - wait / Rules.PAUSE if wait > 0.0 else clampf(player.wrath / c, 0, 1), str(ceili(wait)) if wait > 0.0 else "")
			x += 66


## A shadow that goes round a medal like the hand of a clock: the part that is used up.
func _spent(at: Vector2, r: float, k: float, a: float) -> void:
	if k <= 0.01:
		return
	var pts := PackedVector2Array([at])
	var n := maxi(int(k * 40.0), 2)
	for i in n + 1:
		pts.append(at + Vector2.from_angle(-PI / 2 + TAU * minf(k, 0.999) * i / n) * r)
	_paint.draw_colored_polygon(pts, Color(0.02, 0.02, 0.025, 0.62 * a))


## 0 to 1: whether the ring of the level is on the screen.
func _earning() -> float:
	return smoothstep(0.0, 0.5, maxf(_earned_t, _risen))


## The level in a ring that fills with what is earned. A new level says what it gives.
func _draw_ring(at: Vector2, a: float) -> void:
	if a <= 0.01:
		return
	var up := _risen > 0.0
	var flash := clampf((_risen - 5.0), 0.0, 1.0)
	_behind(Rect2(at + Vector2(-300, -30), Vector2(330, 60)), a * 0.75, 0.15, 0.6)
	_paint.draw_circle(at, 40, Color(0.02, 0.02, 0.025, 0.85 * a), true, -1, true)
	_paint.draw_texture_rect(Look.piece("medal_blue"), Rect2(at - Vector2(34, 34), Vector2(68, 68)), false, Color(1, 1, 1, a))
	_paint.draw_circle(at, 30, Color(Look.BRASS, 0.6 * flash * a), true, -1, true)
	_paint.draw_arc(at, 34, 0, TAU, 64, Color(Look.BONE, 0.16 * a), 3.0, true)
	_paint.draw_arc(at, 34, -PI / 2, -PI / 2 + TAU * maxf(fmod(_ring, 1.0), 0.001), 64, Color(Look.BRASS, a), 4.0, true)
	if flash > 0.0:
		_paint.draw_arc(at, 36 + 34 * (1.0 - flash), 0, TAU, 64, Color(Look.BRASS, flash * a), 2.0, true)
	_text(at + Vector2(0, 11), str(int(_ring)), 32, Color(Look.BONE, a), "caps", 1)
	if not up:
		if _earned > 0:
			_text(at + Vector2(-54, 8), "+%d experience" % _earned, 25, Color(Look.DIM.lightened(0.2), a), "text", 2)
		return
	_text(at + Vector2(-54, -2), "Level %d" % int(_ring), 38, Color(Look.BRASS, a), "caps", 2)
	var words := "A skill point to spend"
	_text(at + Vector2(-54, 30), words, 23, Color(Look.BONE, a), "text", 2)
	var w := Look.font("text", 550).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	Look.draw_key(_paint, Look.key("skills"), at + Vector2(-66 - w - Look.key_width(Look.key("skills"), 27.0) / 2, 23), 27.0, a)


## A dark red breath round the middle of the picture, on the side a blow came from.
## Where the bolt will go, how far the bow is spanned, and how many bolts there are.
func _draw_sight(m: Vector2) -> void:
	var k := player.spanning()
	var c := Color(Look.BONE, 0.35 if k > 0.0 or Game.count("bolt") < 1 else 0.9)
	_paint.draw_circle(m, 3.4, Color(0, 0, 0, 0.5), true, -1, true)
	_paint.draw_circle(m, 2.2, c, true, -1, true)
	for x: float in [-1.0, 1.0]:
		_paint.draw_line(m + Vector2(x * 13, 0), m + Vector2(x * 25, 0), c, 2.0, true)
	if k > 0.0:
		_paint.draw_arc(m, 19.0, -PI / 2, -PI / 2 + TAU * (1.0 - k), 40, Color(Look.BRASS, 0.9), 2.5, true)
	Look.sign(_paint, "bolt", m + Vector2(44, 30), 12.0, Color(Look.BONE, 0.8))
	_text(m + Vector2(62, 38), str(Game.count("bolt")), 24, Color(Look.BONE, 0.9))


func _draw_blows(m: Vector2, a: float) -> void:
	for b: Array in _blows:
		var v: Vector3 = b[0] - player.global_position
		var mid := -PI / 2 - angle_difference(player.yaw + PI, atan2(v.x, v.z))
		var k: float = a * smoothstep(0.0, 0.8, b[1])
		for i in 24:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for e: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
				var t: float = e[0] / 12.0 - 1.0
				var far: float = 1.0 - t * t
				pts.append(m + Vector2.from_angle(mid + t * 0.42) * (318.0 + e[1] * (4.0 + 40.0 * far)))
				cols.append(Color(Color("b01e16"), k * far * (0.85 if e[1] == 0.0 else 0.0)))
			_paint.draw_polygon(pts, cols)


func _round(at: Vector2, r: float, id: String, action: String, ready_: bool, k: float, n: String) -> void:
	var a := _vitals
	if ready_ and not _ready_was.get(id, true):
		_pulse[id] = 1.0
	_ready_was[id] = ready_
	var no: float = _refused.get(action, 0.0)
	at.x += sin(no * 26.0) * 6.0 * no
	_paint.draw_texture_rect(Look.piece("medal_blue" if ready_ else "medal_grey"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))
	Look.sign(_paint, id, at, r * 0.62, Color(Look.BONE if ready_ else Color("8b8579"), a))
	if not ready_:
		_spent(at, r - 3.0, 1.0 - k, a)
	if no > 0.0:
		_paint.draw_arc(at, r - 1.0, 0, TAU, 48, Color(Color("d8392c"), no * a), 3.0, true)
	if _pulse.has(id):
		_paint.draw_arc(at, r + 26 * (1.0 - _pulse[id]), 0, TAU, 48, Color(GOLD, _pulse[id] * a), 2.0, true)
	Look.draw_key(_paint, Look.key(action), at + Vector2(0, r + 6), 24.0, a)
	if n != "":
		_text(at + Vector2(0, 9), n, 27, Color(Look.BONE, a), "text", 1)


func _draw_boss(s: Vector2) -> void:
	var w := minf(820.0, s.x - 1000.0)
	var k := boss.hp / boss.max_hp
	_boss_ghost = maxf(move_toward(_boss_ghost, k, get_process_delta_time() * 0.12), k)
	var at := Vector2(s.x / 2 - w / 2, 92)
	_behind(Rect2(s.x / 2 - 200, 30, 400, 40), _vitals * 0.8, 0.4, 0.8)
	_pin(Vector2(s.x / 2 - Look.font("caps", 550).get_string_size(boss.data.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x / 2 - 34, 50), 18.0, "story", RED, _vitals)
	_text(Vector2(s.x / 2, 62), boss.data.name, 34, Color(Look.BONE, _vitals), "caps", 1)
	_bar(at, w, 11, k, Color("8f1a15"), _boss_ghost)
	var p := boss.posture / boss.max_posture
	if p > 0.01:
		var pw := w * 0.6 * clampf(p, 0, 1)
		_paint.draw_rect(Rect2(s.x / 2 - pw / 2, 112, pw, 5), Color(Color("e0a33c") if boss.state != "broken" else Color.WHITE, _vitals))


## Half of what the strip of the compass shows, in radians.
const SIGHT := 1.2


func _draw_compass(s: Vector2) -> void:
	var w := 292.0
	var c := Vector2(roundf(s.x / 2), 62)
	var a := _vitals
	var head := player.yaw + PI
	_paint.draw_texture_rect(Look.piece("plate"), Rect2(c - Vector2(186, 24), Vector2(372, 48)), false, Color(1, 1, 1, a))
	for i in 24:
		var d := angle_difference(head, i * TAU / 24.0)
		if absf(d) < SIGHT:
			var x := c.x - d / SIGHT * w / 2
			var f := (1.0 - pow(absf(d) / SIGHT, 4)) * a
			if i % 3 == 0:
				var l: String = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"][i / 3]
				var font_ := Look.font("caps", 600)
				var tall := 25 if l.length() == 1 else 17
				_paint.draw_string(font_, Vector2(x - 30, c.y + (8 if l.length() == 1 else 5)), l, HORIZONTAL_ALIGNMENT_CENTER, 60, tall, Color(Look.INKED, f))
			else:
				_paint.draw_line(Vector2(x, c.y - 4), Vector2(x, c.y + 5), Color(Look.INKED, 0.5 * f), 1.5)
	_draw_clock(c + Vector2(230, 4), a)
	for m: Array in marks:
		if typeof(m[1]) == TYPE_OBJECT and not is_instance_valid(m[1]):
			continue
		var v: Vector3 = (m[1].global_position if m[1] is Node3D else m[1]) - player.global_position
		if v.length() < m[2]:
			_pip(c, w, head, v, FIELD.get(m[0], SLATE), PIP[m[0]], 11.0, a)
	# His own marks: the last one always, the others when he is near
	for i in Game.state.marks.size():
		var m: Array = Game.state.marks[i]
		var v := Vector3(m[0], player.global_position.y, m[1]) - player.global_position
		var last: bool = i == Game.state.marks.size() - 1
		if (last or v.length() < 1200.0) and not (last and Game.state.track == "mark"):
			_pip(c, w, head, v, BLUE, "flag", 11.0, a, last)
	if goal != Vector3.INF and _followed != "":
		_pip(c, w, head, goal - player.global_position, RED, "story", 11.0, a * 0.85)
	if lead != Vector3.INF:
		var v := lead - player.global_position
		_pip(c, w, head, v, RED if aim[2] == "story" else GOLD, aim[2], 14.0, a, true)
		if _sought > 0.0:
			var x := c.x - clampf(angle_difference(head, atan2(v.x, v.z)), -1.15, 1.15) / 1.2 * w / 2
			_paint.draw_arc(Vector2(x, c.y), 17.0 + 30.0 * (1.0 - _sought), 0, TAU, 48, Color(aim[3], _sought * a), 2.0, true)
		if v.length() > 7.0:
			var d := clampf(angle_difference(head, atan2(v.x, v.z)), -1.15, 1.15)
			var wide := 48.0 if _rest > 0.0 else 30.0
			_behind(Rect2(c.x - d / 1.2 * w / 2 - wide, c.y + 30, wide * 2.0, 41 if _rest > 0.0 else 22), a, 0.5, 0.6)
			_text(Vector2(c.x - d / 1.2 * w / 2, c.y + 47), "%d m" % int(v.length()), 22, Color(Look.BONE, a), "text", 1)
			if _rest > 0.0:
				_text(Vector2(c.x - d / 1.2 * w / 2, c.y + 68), "%s km in all" % String.num((v.length() + _rest) / 1000.0, 1), 19, Color(Look.BONE, 0.9 * a), "text", 1)


## What stands in blue, red or gold on the compass; everything else hangs there in grey.
const SLATE := Color(0.33, 0.35, 0.38)
const FIELD := {"home": BLUE, "stop": BLUE, "yard": BLUE, "nook": Color(0.16, 0.30, 0.17), "ask": GOLD, "talk": GOLD, "task": GOLD, "camp": RED, "trouble": RED, "robbers": RED, "hunt": RED, "shrine": Color(0.80, 0.77, 0.68), "cross": Color(0.80, 0.77, 0.68), "herb": Color(0.16, 0.30, 0.17), "fir": Color(0.16, 0.30, 0.17), "chest": Color(0.55, 0.36, 0.12)}


## Words and signs on a light shield are dark.
static func _sign_on(field: Color) -> Color:
	return Look.INKED if field.get_luminance() > 0.45 else Look.BONE


func _pip(c: Vector2, w: float, head: float, v: Vector3, color: Color, id: String, r: float, a: float, clamp_ := false) -> void:
	var d := angle_difference(head, atan2(v.x, v.z))
	if clamp_:
		d = clampf(d, -1.15, 1.15)
	if absf(d) < SIGHT:
		_pin(Vector2(c.x - d / SIGHT * w / 2, c.y - 1.0), r, id, color, a, _sign_on(color))


func _draw_world(s: Vector2, a: float) -> void:
	var cam := player.cam
	if not cam.current:
		return
	if lead != Vector3.INF:
		var p := lead + Vector3.UP * 2.1
		var d := player.global_position.distance_to(lead)
		if d > 7.0 and not cam.is_position_behind(p):
			var q := cam.unproject_position(p)
			if Rect2(480, 160, s.x - 960, s.y - 520).has_point(q):
				var r := 7.0
				var k := clampf((d - 7.0) / 6.0, 0.0, 0.85) * a
				_paint.draw_polyline(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0), q + Vector2(0, -r)]), Color(Look.BONE, k), 2.0, true)
	# A sign over whoever needs him or waits for him, that goes where they go
	for m: Array in marks + ([["task", lead_on, 60.0]] if is_instance_valid(lead_on) else []):
		if typeof(m[1]) != TYPE_OBJECT or not is_instance_valid(m[1]):
			continue
		var p: Vector3 = m[1].global_position + Vector3.UP * 2.15
		var d := player.global_position.distance_to(p)
		if d < 45.0 and not cam.is_position_behind(p):
			var q := cam.unproject_position(p)
			var k := a * smoothstep(45.0, 32.0, d) * 0.9
			var field: Color = FIELD.get(m[0], SLATE)
			_pin(q, 17.0, PIP[m[0]], field, k, _sign_on(field))
	for o: Node in get_tree().get_nodes_in_group("fighters"):
		var f := o as Foe
		if f == null or f.team == 0 or not f.alive() or not f.visible or f == boss:
			continue
		var top := f.global_position + Vector3.UP * (2.15 * f.size * f.person.skeleton.motion_scale + 0.15)
		if (f == player.lock or f.hp < f.max_hp) and player.flat_to(f) < 22.0 and not cam.is_position_behind(top):
			var q := cam.unproject_position(top)
			if q.y < 150 or q.y > s.y - 160:
				continue
			_bar(q - Vector2(38, 0), 76, 5, f.hp / f.max_hp, Color("a3201a"))
			if f.posture > 1.0:
				var w := 76.0 * clampf(f.posture / f.max_posture, 0, 1)
				_paint.draw_rect(Rect2(q.x - w / 2, q.y + 9, w, 3), Color(Color("e0a33c") if f.state != "broken" else Color.WHITE, a))
	var l := player.lock
	if l and is_instance_valid(l) and l.alive() and l.visible:
		var c := player.focus
		if not cam.is_position_behind(c):
			var q := cam.unproject_position(c)
			_paint.draw_circle(q, 5.0, Color(0, 0, 0, 0.5 * a), true, -1, true)
			_paint.draw_circle(q, 3.2, Color(Look.BONE, a), true, -1, true)


# ---- What the story asks for ----

func objective_text() -> String:
	return _task


func objective(text: String, at := Vector3.INF) -> void:
	goal = at
	if text == _task:
		return
	_task = text
	# What was asked is ticked off, then the next thing takes its place
	var late := 0.0
	for c in _objective.get_children():
		_objective.remove_child(c)
		if c.modulate.a < 0.5 or c.is_queued_for_deletion():
			c.queue_free()
			continue
		_was.add_child(c)
		_tick = 1.0
		late = 1.2
		var t := c.create_tween()
		t.tween_property(c, "self_modulate", Look.BRASS, 0.25)
		t.tween_interval(0.45)
		t.tween_property(c, "modulate:a", 0.0, 0.5)
		t.tween_callback(c.queue_free)
	if text == "":
		return
	var l := Look.para(text, 28)
	l.custom_minimum_size.x = 400
	_objective.add_child(l)
	l.modulate.a = 0.0
	l.self_modulate = Look.BRASS
	var n := l.create_tween()
	n.tween_interval(late + 0.01)
	n.tween_property(l, "modulate:a", 1.0, 0.6)
	n.tween_property(l, "self_modulate", Color.WHITE, 1.4)


func prompt(action: String, words: String) -> void:
	var k := Look.key(action) + words + str(Game.gamepad)
	if k == _prompt_text:
		return
	_prompt_text = k
	for c in _prompt.get_children():
		c.queue_free()
	if words != "":
		_prompt.add_child(Look.hint(action, words, 28, true))


## What he can say to whoever has spoken to him: one line until he holds the button, then every answer with its key.
var _answers := VBoxContainer.new()
var _answers_for := ""


func answers(words: Array, open_: bool) -> void:
	var k := "%s%s%s" % [words, open_, Game.gamepad]
	if k == _answers_for:
		return
	_answers_for = k
	if _answers.get_parent() == null:
		_place(_answers, Vector2(1, 1), Vector2(-864, -470), Vector2(800, 290))
		_answers.add_theme_constant_override("separation", 12)
		_answers.alignment = BoxContainer.ALIGNMENT_END
	for c in _answers.get_children():
		c.queue_free()
	if words.is_empty():
		return
	if not open_:
		_answers.add_child(Look.hint("heavy", "Hold to answer", 27, true))
		return
	for i in words.size():
		_answers.add_child(Look.hint("ability_%d" % (i + 1), words[i], 30, true))


## The hour: sun or moon on their way across a small arch, at the end of the compass.
func _draw_clock(at: Vector2, a: float) -> void:
	if Game.state.hour < 0.0:
		return
	var h := fposmod(Game.state.hour, 24.0)
	var sun := h >= 6.5 and h < 18.0
	var k := (h - 6.5) / 11.5 if sun else fposmod(h - 18.0, 24.0) / 12.5
	_behind(Rect2(at + Vector2(-30, -26), Vector2(118, 44)), a * 0.7, 0.3, 0.7)
	_paint.draw_arc(at + Vector2(0, 8), 20.0, PI, TAU, 32, Color(Look.BONE, 0.40 * a), 1.5, true)
	_paint.draw_line(at + Vector2(-25, 8), at + Vector2(25, 8), Color(Look.BONE, 0.40 * a), 1.5, true)
	var p := at + Vector2(0, 8) + Vector2.from_angle(PI + PI * k) * 20.0
	if sun:
		_paint.draw_circle(p, 6.0, Color(Color("f0b45a"), a), true, -1, true)
	else:
		_paint.draw_circle(p, 6.0, Color(Color("b9cdf0"), a), true, -1, true)
		_paint.draw_circle(p + Vector2(2.8, -1.6), 4.6, Color(Color("1c222e"), a), true, -1, true)
	_text(at + Vector2(36, 9), "%d:%02d" % [int(h), int(h * 6.0) % 6 * 10], 21, Color(Look.BONE, 0.85 * a))


func tip(action: String, words: String, secs := 7.0) -> void:
	if words == "":
		_tell(null, secs)
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.add_child(Look.cap(Look.key(action), 23))
	var l := Look.ink(Look.para(words, 26))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	_tell(h, secs)


## A technique, the first time a fight calls for it.
func lesson(q: Array) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(Look.pic(q[0], 54, Look.BONE))
	h.add_child(Look.ink(Look.label(q[1], 32, Look.INKED, "caps", 600)))
	v.add_child(h)
	v.add_child(Look.keys_of(q[2], 22, true, true))
	v.add_child(Look.ink(Look.para(q[3], 25)))
	_tell(v, 11.0)


func _tell(what: Control, secs: float) -> void:
	for c in _tip.get_children():
		c.queue_free()
	if what == null:
		return
	var p := Look.panel(28, "paper", "frame")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(what)
	_tip.add_child(p)
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.35)
	t.tween_interval(secs)
	t.tween_property(p, "modulate:a", 0.0, 0.5)
	t.tween_callback(p.queue_free)


## With an icon it is something found or won, and the words under it say what.
func banner(big: String, small := "", secs := 3.6, color := Look.BONE, id := "", words := "") -> void:
	for c in _banner.get_children():
		c.queue_free()
	var parts: Array[Control] = []
	_banner.offset_top = LOW if _low else 230.0 if id == "" or doubt >= 0.0 else 128.0
	if id != "" and not _low:
		var m := Look.medal(id, 116.0, Look.BONE, "great_blue" if color == Look.FROST else ("great_gold" if color == Look.BRASS else "great_red"))
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		parts.append(m)
	if small != "":
		var u := Look.label(small, 28, Look.BONE, "italic")
		parts.append(u)
	var b := Look.label(big, 62, Look.GOLD if color in [Look.BONE, Look.BRASS] else color, "caps")
	parts.append(b)
	parts.append(Look.ornament())
	if words != "":
		parts.append(Look.para(words, 28, Look.BONE, "italic"))
	for p in parts:
		if p is Label:
			(p as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner.add_child(p)
		p.modulate.a = 0.0
		var t := p.create_tween()
		t.tween_property(p, "modulate:a", 1.0, 0.9)
		t.tween_interval(secs)
		t.tween_property(p, "modulate:a", 0.0, 1.2)
		t.tween_callback(p.queue_free)


func subtitle(who: String, text: String) -> void:
	if not Game.settings.subtitles or text == "":
		_fade_subs(0.0, 0.18)
		return
	_speaker.text = who
	_line.text = text
	_line_size = [28, 33, 42][Game.settings.subtitle_size]
	_line.add_theme_font_size_override("font_size", _line_size)
	_speaker.add_theme_font_size_override("font_size", int(_line_size * 0.8))
	_fade_subs(1.0, 0.12)


func _fade_subs(to: float, secs: float) -> void:
	if _subs_tween:
		_subs_tween.kill()
	_subs_tween = create_tween()
	_subs_tween.tween_property(_subs, "modulate:a", to, secs)


## short: one of the little films, whose title stands under the faces; when it ends, the title makes room for the game.
func cinema(on: bool, skippable := true, short := false) -> void:
	if _low and not on:
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(_banner, "offset_top", 128.0, 0.6)
	_low = on and short
	_subs.offset_top = -130.0 if _low else -340.0
	_subs.offset_bottom = -8.0 if _low else -112.0
	_cine = on
	_skip.visible = on and skippable


## Hides everything while a scene is hurried through, and gives it back softly.
func cover(on: bool) -> void:
	if _cover_tween:
		_cover_tween.kill()
	_cover_tween = create_tween()
	_cover_tween.tween_property(_cover, "modulate:a", 1.0 if on else 0.0, 0.0 if on else 0.6)


## True while the picture is black.
func dark() -> bool:
	return _black.color.a > 0.95


func in_cinema() -> bool:
	return _cine


## Of two fades at once the later one counts; the earlier only runs out its time.
func fade(to: float, secs := 0.8) -> void:
	_fades += 1
	var mine := _fades
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_method(func(a: float) -> void:
		if mine == _fades:
			_black.color.a = a, _black.color.a, to, maxf(secs, 0.01))
	await t.finished


func _on_gain(what: String, n: int) -> void:
	var words := ""
	var color := Look.DIM
	var id := what
	match what:
		"xp":
			_earned += n
			_earned_t = 4.0
		"ore":
			words = "+%d silver ore" % n if n > 0 else ""
			color = Look.FROST
		"coins":
			words = "+%d %s" % [n, "coin" if n == 1 else "coins"]
			color = Look.BRASS
		"worn off":
			id = Rules.GOODS.keys()[n]
			words = "%s wears off" % Rules.GOODS[id].name
		"flask":
			words = "+%d flask" % n
			color = Look.BRASS
		"ability":
			id = Rules.ABILITY_ORDER[n]
			banner(Rules.ABILITIES[id].name, "A new power", 4.0, Look.BONE, id)
	if what.begins_with("goods:"):
		id = what.trim_prefix("goods:")
		words = Rules.GOODS[id].name + (" ×%d" % n if n > 1 else "")
		color = Look.BONE
	if words != "":
		gain(words, color, id)


func gain(words: String, color := Look.DIM, id := "") -> void:
	while _gains.get_child_count() > 6:
		var c := _gains.get_child(0)
		_gains.remove_child(c)
		c.queue_free()
	var l := Look.para(words, 27, Look.GOLD if color in [Look.BONE, Look.BRASS] else color.lightened(0.15))
	if id != "":
		l.set_meta("icon", id)
	_gains.add_child(l)
	var t := l.create_tween()
	t.tween_interval(3.4)
	t.tween_property(l, "modulate:a", 0.0, 0.8)
	t.tween_callback(l.queue_free)


## Puts a choice to the player; returns the index.
func choose(question: String, options: Array) -> int:
	asked.emit()
	for c in _choice.get_children():
		c.queue_free()
	for box: Control in [_banner, _tip, _prompt]:
		for c in box.get_children():
			c.queue_free()
	_prompt_text = ""
	var was := _cine
	_cine = true
	subtitle("", "")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	var q := Look.label(question, 46, Look.BONE, "caps")
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(q)
	v.add_child(Look.ornament(560))
	v.add_child(Look.gap(14))
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 48)
	v.add_child(cards)
	var picked := [-1]
	var shown := Time.get_ticks_msec()
	for i in options.size():
		var b := _card(options[i][2], options[i][0], options[i][1])
		# Whoever is still swinging or skipping words has not chosen yet
		b.pressed.connect(func() -> void:
			if Time.get_ticks_msec() - shown > 700:
				picked[0] = i)
		cards.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()
	var could_skip := _skip.visible
	_skip.visible = false
	_choice.add_child(v)
	_choice.visible = true
	_choice.modulate.a = 0.0
	create_tween().tween_property(_choice, "modulate:a", 1.0, 0.5)
	Game.hold_mouse(false)
	while picked[0] < 0:
		if Game.autoplay >= 0:
			await get_tree().create_timer(1.0).timeout
			picked[0] = Game.autoplay
		await get_tree().process_frame
	_choice.visible = false
	_skip.visible = could_skip
	_cine = was
	Game.hold_mouse(true)
	return picked[0]


## The list of answers that is open, if one is.
var _replies: Control
var _said := -1


## What he can say next, at the side of the picture, so that the face he speaks to stays free: rows of [_, words, icon, whether he
## has said it before]. Takes a click, a number or the stick; Escape is the last of them. It closes with the scene it belongs to.
## sure: how many of them a test may pick from.
func reply(name_: String, rows: Array, sure: int) -> int:
	asked.emit()
	subtitle("", "")
	if Game.autoplay >= 0:
		await get_tree().create_timer(0.1).timeout
		return mini(Game.autoplay, sure - 1) if sure > 0 else rows.size() - 1
	if _replies:
		_replies.queue_free()
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.draw.connect(func() -> void:
		# No box: the picture only grows darker towards its edge
		var to := 980.0
		list.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(to, 0), Vector2(to, list.size.y), Vector2(0, list.size.y)]), PackedColorArray([Color(0, 0, 0, 0.78), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.78)])))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_child(v)
	v.add_child(Look.label(name_, 34, Look.GOLD, "caps"))
	v.add_child(Look.gap(8))
	_said = -1
	var shown := Time.get_ticks_msec()
	for i in rows.size():
		var b := Look.mark(Look.dress(Button.new(), 29, false, "text"), rows[i][2], 27)
		b.text = rows[i][1]
		b.add_theme_color_override("font_color", Look.BONE if rows[i].size() < 4 or not rows[i][3] else Look.DIM)
		# The leaf comes from the edge of the picture
		var leaf := Look.glow()
		leaf.expand_margin_left = 140.0
		leaf.content_margin_left = 22
		leaf.content_margin_top = 8
		leaf.content_margin_bottom = 8
		for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, leaf)
		# Whoever was still skipping words has not chosen yet
		b.pressed.connect(func() -> void:
			if Time.get_ticks_msec() - shown > 250:
				_said = i)
		v.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()
	_replies = list
	add_child(Look.fill(list))
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 100
	v.offset_right = 720
	list.modulate.a = 0.0
	list.create_tween().tween_property(list, "modulate:a", 1.0, 0.25)
	_skip.visible = false
	Game.hold_mouse(false)
	while _said < 0 and _cine and _replies == list:
		await get_tree().process_frame
	list.queue_free()
	if _replies == list:
		_replies = null
		_skip.visible = _cine
		if not get_tree().paused:
			Game.hold_mouse(true)
	return _said if _said >= 0 else rows.size() - 1


func _input(e: InputEvent) -> void:
	if _replies == null or get_tree().paused:
		return
	var rows := _replies.find_children("*", "Button", true, false)
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		_said = rows.size() - 1
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode < KEY_1 + rows.size():
		_said = e.physical_keycode - KEY_1
	else:
		return
	get_viewport().set_input_as_handled()


## One of the ways a choice can go: its sign, its name, and what it costs.
func _card(id: String, name_: String, words: String) -> Button:
	var b := Look.dress(Button.new(), 30)
	b.custom_minimum_size = Vector2(470, 440)
	for st: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		Look.ground(b)
		if b.has_focus():
			b.draw_style_box(Look.slab("slot_on", Vector2(16, 16)), Rect2(Vector2.ZERO, b.size).grow(7)))
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 34)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(Look.fill(m))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	v.add_child(Look.medal(id, 176))
	v.add_child(Look.gap(4))
	for l: Label in [Look.para(name_, 42, Look.BONE, "caps"), Look.para(words, 27, Look.DIM, "italic")]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return b
