class_name Hud
extends CanvasLayer
## Everything drawn over play. The screen is divided into fixed zones so no two elements can meet:
## top left objective, top middle compass or boss, top right gains, centre banners, lower middle prompt then subtitles,
## bottom left vitals, bottom right abilities.

const PIP := {"shrine": "bell", "camp": "camp", "hunt": "board", "name": "names", "smith": "sfx", "talk": "subtitles"}
const MARK := {"goal": Look.BLOOD, "shrine": Look.BRASS, "camp": Color("c9583a"), "hunt": Color("d8d2c4"), "name": Look.FROST, "smith": Look.BRASS, "talk": Look.BONE}

var player: Player
var goal := Vector3.INF
var marks: Array = []
var boss: Foe
## How close the Perchten are to seeing a man under the mask: 0 to 1, or below 0 when it does not matter.
var doubt := -1.0
var _paint := Control.new()
var _over := Control.new()
var _shade := ColorRect.new()
var _mat := ShaderMaterial.new()
var _objective := VBoxContainer.new()
var _gains := VBoxContainer.new()
var _prompt := CenterContainer.new()
var _prompt_text := ""
var _subs := VBoxContainer.new()
var _subs_tween: Tween
var _speaker: Label
var _line: Label
var _line_size := 33
var _banner := VBoxContainer.new()
var _tip := CenterContainer.new()
var _skip := MarginContainer.new()
var _black := ColorRect.new()
var _choice := CenterContainer.new()
var _task := ""
var _ghost := 100.0
var _boss_ghost := 1.0
var _hurt := 0.0
var _bars := 0.0
var _cine := false
var _xp_shown := 0.0
var _vitals := 1.0


func _ready() -> void:
	layer = 5
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float hurt = 0.0;\nuniform float low = 0.0;\nuniform float frost = 0.0;\nuniform float hour = 0.0;\nvoid fragment() {\n\tvec2 c = UV - 0.5;\n\tfloat v = smoothstep(0.30, 0.78, length(c * vec2(1.05, 0.95)));\n\tfloat e = max(hurt, low * (0.75 + 0.25 * sin(TIME * 5.0)));\n\tvec3 col = mix(vec3(0.0), vec3(0.30, 0.0, 0.0), clamp(e * 1.6, 0.0, 1.0));\n\tcol = mix(col, vec3(0.10, 0.0, 0.02), hour);\n\tCOLOR = vec4(col, clamp(v * (0.34 + e * 0.75 + hour * 0.45), 0.0, 0.92));\n}"
	_mat.shader = sh
	_shade.material = _mat
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.fill(_shade))
	for c: Control in [_paint, _over]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(Look.fill(c))
	_paint.draw.connect(_draw_play)
	_over.draw.connect(_draw_bars)
	_place(_objective, Vector2(0, 0), Vector2(64, 46), Vector2(410, 200))
	_objective.add_theme_constant_override("separation", 4)
	_place(_gains, Vector2(1, 0), Vector2(-424, 46), Vector2(360, 330))
	_gains.add_theme_constant_override("separation", 6)
	_place(_banner, Vector2(0.5, 0), Vector2(-530, 230), Vector2(1060, 230))
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_place(_tip, Vector2(0.5, 1), Vector2(-700, -396), Vector2(1400, 64))
	_place(_prompt, Vector2(0.5, 1), Vector2(-480, -318), Vector2(960, 54))
	_place(_subs, Vector2(0.5, 1), Vector2(-540, -252), Vector2(1080, 180))
	_subs.alignment = BoxContainer.ALIGNMENT_BEGIN
	_subs.add_theme_constant_override("separation", 0)
	_speaker = Look.label("", 26, Look.BRASS, "caps")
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
	_place(_skip, Vector2(1, 1), Vector2(-250, -58), Vector2(200, 40))
	_skip.add_child(Look.hint("skip", "Skip", 21))
	_skip.visible = false
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.fill(_black))
	move_child(_subs, -1)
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
	p.damaged.connect(func(n: float) -> void: _hurt = clampf(0.35 + n * 0.02, 0.0, 1.0))


func _process(dt: float) -> void:
	_hurt = move_toward(_hurt, 0.0, dt * 1.6)
	_bars = move_toward(_bars, 1.0 if _cine else 0.0, dt * 2.2)
	_vitals = move_toward(_vitals, 0.0 if _cine else 1.0, dt * 3.0)
	for c: Control in [_objective, _gains, _prompt, _tip]:
		c.modulate.a = _vitals
	if player and is_instance_valid(player):
		_ghost = move_toward(_ghost, player.hp, dt * 45.0) if _ghost > player.hp else player.hp
		_mat.set_shader_parameter("low", clampf(1.0 - player.hp / (player.max_hp * 0.35), 0.0, 1.0) if player.alive() and not _cine else 0.0)
		_mat.set_shader_parameter("hour", clampf(player.hour, 0.0, 1.0))
	_mat.set_shader_parameter("hurt", _hurt)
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
		_paint.draw_rect(frame, Color(Look.BRASS, 0.42 * a), false, 1.0)
	if ghost > k:
		_paint.draw_rect(Rect2(at, Vector2(w * clampf(ghost, 0, 1), h)), Color(0.85, 0.72, 0.5, 0.65 * a))
	var f := w * clampf(k, 0, 1)
	if f > 0.5:
		var dark := Color(color.darkened(0.45), a)
		var lit := Color(color.lightened(0.10), a)
		_paint.draw_polygon(PackedVector2Array([at, at + Vector2(f, 0), at + Vector2(f, h), at + Vector2(0, h)]), PackedColorArray([dark, lit, Color(color.darkened(0.15), a), dark]))
		_paint.draw_rect(Rect2(at, Vector2(f, maxf(h * 0.22, 1.0))), Color(1, 1, 1, 0.14 * a))


## Darkens the picture softly behind something that must be read.
func _behind(r: Rect2, a: float, wide := 0.35, high := 0.9) -> void:
	if a > 0.01 and r.size.x > 1.0:
		_paint.draw_texture_rect(Look.soft(), r.grow_individual(r.size.x * wide, r.size.y * high, r.size.x * wide, r.size.y * high), false, Color(1, 1, 1, a))


func _behind_words() -> void:
	for box: Control in [_objective, _prompt]:
		for c: Control in box.get_children():
			if not c.is_queued_for_deletion():
				_behind(c.get_global_rect(), c.modulate.a * _vitals * (1.0 if box == _prompt else 0.8), 0.25, 0.8)
	for l: Label in _gains.get_children():
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		var r := l.get_global_rect()
		_behind(Rect2(r.end.x - w, r.position.y, w, r.size.y), l.modulate.a * _vitals * 0.75, 0.3, 0.6)
		if l.has_meta("icon"):
			Look.sign(_paint, l.get_meta("icon"), Vector2(r.end.x - w - 24, r.get_center().y), 14.0, Color(l.get_theme_color("font_color"), l.modulate.a * _vitals))
	for c: Control in _banner.get_children():
		if c is Label and not c.is_queued_for_deletion():
			var w: float = c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			var r := c.get_global_rect()
			_behind(Rect2(r.get_center().x - w / 2, r.position.y, w, r.size.y), c.modulate.a * 0.6, 0.35, 0.7)
	if _subs.modulate.a > 0.01 and _line.text != "":
		var r := _line.get_global_rect()
		var w := minf(_line.get_theme_font("font").get_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _line_size).x, r.size.x)
		_behind(Rect2(r.get_center().x - w / 2, r.position.y, w, r.size.y), _subs.modulate.a * 0.85, 0.12, 0.75)


func _text(at: Vector2, s: String, size: int, color: Color, kind := "text", align := 0) -> void:
	var f := Look.font(kind, 550)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5 * align, 0)
	_paint.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.6 * color.a))
	_paint.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_play() -> void:
	if player == null or not is_instance_valid(player) or _vitals <= 0.01:
		return
	var s := _paint.size
	var a := _vitals
	_behind_words()
	if _task != "" and _objective.get_child_count() > 0:
		Look.sign(_paint, "story", Vector2(40, 67), 15.0, Color(Color("e0402f"), a))
	# Vitals
	var o := Vector2(64, s.y - 118)
	_bar(o, 2.7 * player.max_hp, 15, player.hp / player.max_hp, Color("a3201a"), _ghost / player.max_hp)
	Look.sign(_paint, "r6" if player.hp < player.max_hp * 0.35 else "heart", o + Vector2(-22, 7), 13.0, Color(Color("d8392c"), a))
	if player.stamina < player.max_stamina() - 1.0:
		_bar(o + Vector2(0, -20), 1.6 * player.max_stamina(), 5, player.stamina / player.max_stamina(), Color("b9ad8c"))
	if not Game.state.abilities.is_empty():
		Look.sign(_paint, "winter", o + Vector2(-22, 32), 10.0, Color(Color("7db8dc"), a))
		_bar(o + Vector2(0, 28), 230, 8, player.wrath / 100.0, Color("5f9fc9"))
	# Flasks and abilities
	var r := Vector2(s.x - 92, s.y - 84)
	_round(r, 34, "flask", Look.key("heal"), player.flasks > 0, 1.0, str(player.flasks))
	var x := r.x - 96
	for i in range(3, -1, -1):
		var id: String = Rules.ABILITY_ORDER[i]
		if id in Game.state.abilities:
			var c := Rules.cost(id)
			_round(Vector2(x, r.y), 28, id, Look.key("ability_%d" % (i + 1)), player.wrath >= c, clampf(player.wrath / c, 0, 1), "")
			x -= 76
	if boss and is_instance_valid(boss) and boss.alive():
		_draw_boss(s)
	else:
		_boss_ghost = 1.0
		_draw_compass(s)
	if doubt >= 0.0:
		_text(Vector2(s.x / 2, 154), "Suspicion", 24, Color(Look.BONE, 0.55 + 0.45 * doubt), "caps", 1)
		_bar(Vector2(s.x / 2 - 170, 166), 340, 9, doubt, Color("b9ad8c").lerp(Color("d0261a"), doubt))
	_draw_world(s, a)


func _round(at: Vector2, r: float, id: String, key: String, ready_: bool, k: float, n: String) -> void:
	var a := _vitals
	_paint.draw_circle(at, r + 3, Color(0.02, 0.02, 0.025, 0.80 * a), true, -1, true)
	if ready_:
		_paint.draw_circle(at, r - 3, Color(Look.BRASS, 0.16 * a), true, -1, true)
	_paint.draw_arc(at, r, 0, TAU, 48, Color(Look.BONE, 0.16 * a), 2.0, true)
	_paint.draw_arc(at, r, -PI / 2, -PI / 2 + TAU * k, 48, Color(Look.BRASS if ready_ else Look.FROST.darkened(0.35), a), 3.0, true)
	Look.sign(_paint, id, at, r * 0.66, Color(Look.BONE if ready_ else Color("8b8579"), a))
	# The key stands on the rim, on a cap of its own
	var f := Look.font("text", 600)
	Look.draw_key(_paint, key, at + Vector2(0, r + 9), 27.0, a)
	if n != "":
		var p := at + Vector2(r, -r) * 0.78
		_paint.draw_circle(p, 14, Color(0.02, 0.02, 0.025, 0.95 * a), true, -1, true)
		_paint.draw_arc(p, 14, 0, TAU, 28, Color(Look.BRASS if ready_ else Look.BLOOD, a), 1.5, true)
		_paint.draw_string(f, p + Vector2(-14, 7), n, HORIZONTAL_ALIGNMENT_CENTER, 28, 21, Color(Look.BONE, a))


func _draw_boss(s: Vector2) -> void:
	var w := minf(820.0, s.x - 1000.0)
	var k := boss.hp / boss.max_hp
	_boss_ghost = maxf(move_toward(_boss_ghost, k, get_process_delta_time() * 0.12), k)
	var at := Vector2(s.x / 2 - w / 2, 92)
	_behind(Rect2(s.x / 2 - 200, 30, 400, 40), _vitals * 0.8, 0.4, 0.8)
	Look.sign(_paint, "story", Vector2(s.x / 2 - Look.font("caps", 550).get_string_size(boss.data.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x / 2 - 30, 52), 16.0, Color(Color("e0402f"), _vitals))
	_text(Vector2(s.x / 2, 62), boss.data.name, 34, Color(Look.BONE, _vitals), "caps", 1)
	_bar(at, w, 11, k, Color("8f1a15"), _boss_ghost)
	var n: int = boss.data.get("phases", []).size()
	for i in range(1, n):
		_paint.draw_line(at + Vector2(w * i / n, -3), at + Vector2(w * i / n, 14), Color(0, 0, 0, _vitals), 3)
	var p := boss.posture / boss.max_posture
	if p > 0.01:
		var pw := w * 0.6 * clampf(p, 0, 1)
		_paint.draw_rect(Rect2(s.x / 2 - pw / 2, 112, pw, 5), Color(Color("e0a33c") if boss.state != "broken" else Color.WHITE, _vitals))


func _draw_compass(s: Vector2) -> void:
	var w := minf(640.0, s.x - 1000.0)
	var c := Vector2(s.x / 2, 62)
	var a := _vitals * 0.95
	var head := player.yaw + PI
	_behind(Rect2(c + Vector2(-w / 2, -12), Vector2(w, 34)), a * 0.8, 0.08, 0.9)
	_paint.draw_line(c + Vector2(-w / 2, 12), c + Vector2(w / 2, 12), Color(Look.BONE, 0.30 * a), 1.0)
	for i in 24:
		var d := angle_difference(head, i * TAU / 24.0)
		if absf(d) < 1.2:
			var x := c.x - d / 1.2 * w / 2
			var f := (1.0 - pow(absf(d) / 1.2, 3)) * a
			if i % 6 == 0:
				_text(Vector2(x, c.y + 4), ["S", "E", "N", "W"][i / 6], 20, Color(Look.BONE, f), "caps", 1)
			else:
				_paint.draw_line(Vector2(x, c.y + 6), Vector2(x, c.y + 12), Color(Look.BONE, 0.45 * f), 1.0)
	for m: Array in marks:
		var v: Vector3 = m[1] - player.global_position
		if v.length() < m[2]:
			_pip(c, w, head, v, MARK[m[0]], PIP[m[0]], 9.0, a)
	if goal != Vector3.INF:
		var v := goal - player.global_position
		_pip(c, w, head, v, Color("e0402f"), "story", 12.0, a, true)
		if v.length() > 7.0:
			var d := clampf(angle_difference(head, atan2(v.x, v.z)), -1.15, 1.15)
			_behind(Rect2(c.x - d / 1.2 * w / 2 - 30, c.y + 42, 60, 22), a, 0.5, 0.6)
			_text(Vector2(c.x - d / 1.2 * w / 2, c.y + 58), "%d m" % int(v.length()), 19, Color(Look.BONE, 0.85 * a), "text", 1)


func _pip(c: Vector2, w: float, head: float, v: Vector3, color: Color, id: String, r: float, a: float, clamp_ := false) -> void:
	var d := angle_difference(head, atan2(v.x, v.z))
	if clamp_:
		d = clampf(d, -1.15, 1.15)
	if absf(d) < 1.2:
		var p := Vector2(c.x - d / 1.2 * w / 2, c.y + 26)
		_paint.draw_circle(p, r + 3.0, Color(0.02, 0.02, 0.025, 0.75 * a), true, -1, true)
		Look.sign(_paint, id, p, r, Color(color, a))


func _draw_world(s: Vector2, a: float) -> void:
	var cam := player.cam
	if not cam.current:
		return
	if goal != Vector3.INF:
		var p := goal + Vector3.UP * 2.1
		var d := player.global_position.distance_to(goal)
		if d > 7.0 and not cam.is_position_behind(p):
			var q := cam.unproject_position(p)
			if Rect2(480, 160, s.x - 960, s.y - 520).has_point(q):
				var r := 7.0
				var k := clampf((d - 7.0) / 6.0, 0.0, 0.85) * a
				_paint.draw_polyline(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0), q + Vector2(0, -r)]), Color(Look.BONE, k), 2.0, true)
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
	_task = text
	for c in _objective.get_children():
		c.queue_free()
	if text == "":
		return
	var l := Look.para(text, 28)
	l.custom_minimum_size.x = 400
	_objective.add_child(l)
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.8)


func prompt(action: String, words: String) -> void:
	var k := Look.key(action) + words + str(Game.gamepad)
	if k == _prompt_text:
		return
	_prompt_text = k
	for c in _prompt.get_children():
		c.queue_free()
	if words != "":
		_prompt.add_child(Look.hint(action, words, 28))


func tip(action: String, words: String, secs := 7.0) -> void:
	for c in _tip.get_children():
		c.queue_free()
	if words == "":
		return
	var p := Look.panel(12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(Look.hint(action, words, 26))
	_tip.add_child(p)
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.35)
	t.tween_interval(secs)
	t.tween_property(p, "modulate:a", 0.0, 0.5)
	t.tween_callback(p.queue_free)


func banner(big: String, small := "", secs := 3.6, color := Look.BONE) -> void:
	for c in _banner.get_children():
		c.queue_free()
	var parts: Array[Control] = []
	if small != "":
		var u := Look.label(small, 24, Look.DIM, "caps")
		parts.append(u)
	var b := Look.label(big, 68, color, "caps")
	parts.append(b)
	parts.append(Look.ornament())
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


func cinema(on: bool, skippable := true) -> void:
	_cine = on
	_skip.visible = on and skippable


## True while the picture is black.
func dark() -> bool:
	return _black.color.a > 0.95


func in_cinema() -> bool:
	return _cine


func fade(to: float, secs := 0.8) -> void:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_black, "color:a", to, maxf(secs, 0.01))
	await t.finished


func _on_gain(what: String, n: int) -> void:
	var words := ""
	var color := Look.DIM
	var id := what
	match what:
		"xp": words = "+%d experience" % n
		"ore":
			words = "+%d silver ore" % n if n > 0 else ""
			color = Look.FROST
		"level":
			words = "Level %d. One skill point" % n
			color = Look.BRASS
			Sound.play("level", -4.0)
		"ability":
			id = Rules.ABILITY_ORDER[n]
			words = "Learned: " + Rules.ABILITIES[Rules.ABILITY_ORDER[n]].name
			color = Look.BRASS
	if words != "":
		gain(words, color, id)


func gain(words: String, color := Look.DIM, id := "") -> void:
	while _gains.get_child_count() > 6:
		var c := _gains.get_child(0)
		_gains.remove_child(c)
		c.queue_free()
	var l := Look.para(words, 25, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if id != "":
		l.set_meta("icon", id)
	_gains.add_child(l)
	var t := l.create_tween()
	t.tween_interval(3.4)
	t.tween_property(l, "modulate:a", 0.0, 0.8)
	t.tween_callback(l.queue_free)


## Puts a choice to the player; returns the index.
func choose(question: String, options: Array) -> int:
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	while picked[0] < 0:
		if Game.autoplay >= 0:
			await get_tree().create_timer(1.0).timeout
			picked[0] = Game.autoplay
		await get_tree().process_frame
	_choice.visible = false
	_skip.visible = could_skip
	_cine = was
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return picked[0]


## One of the ways a choice can go: its sign, its name, and what it costs.
func _card(id: String, name_: String, words: String) -> Button:
	var b := Look.dress(Button.new(), 30)
	b.custom_minimum_size = Vector2(470, 440)
	b.add_theme_stylebox_override("normal", Look.box(Color(0.03, 0.032, 0.038, 0.90), 0))
	for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, Look.box(Color(0.20, 0.03, 0.03, 0.94), 0, Look.BRASS))
	b.draw.connect(Look.corners.bind(b))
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
