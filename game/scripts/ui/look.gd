class_name Look
## One typographic and colour system for every screen: ink, bone, blood and a little brass.

const BONE := Color("e6dfd0")
const DIM := Color("a39c8e")
const FAINT := Color("6d675d")
const BLOOD := Color("b3241c")
const BRASS := Color("c79a55")
const FROST := Color("8fc4e6")
const INK := Color("08090b")

static var _f := {}


static func font(kind := "text", weight := 450) -> Font:
	var k := "%s%d" % [kind, weight]
	if not _f.has(k):
		var file: FontFile = load("res://assets/fonts/%s.ttf" % {"text": "EBGaramond", "italic": "EBGaramond-Italic", "caps": "CormorantSC", "black": "UnifrakturCook"}[kind])
		if kind in ["text", "italic"]:
			var v := FontVariation.new()
			v.base_font = file
			v.variation_opentype = {"wght": weight}
			_f[k] = v
		else:
			_f[k] = file
	return _f[k]


static func label(text: String, size := 24, color := BONE, kind := "text", weight := 450) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind, weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func para(text: String, size := 24, color := BONE, kind := "text") -> Label:
	var l := label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func box(color := Color(0.03, 0.032, 0.038, 0.88), margin := 28, line := Color(0.78, 0.6, 0.33, 0.28)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = line
	s.set_border_width_all(1)
	s.set_content_margin_all(margin)
	return s


static func panel(margin := 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.03, 0.032, 0.038, 0.88), margin))
	return p


static func button(text: String, size := 30, center := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font("caps"))
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_color"]:
		b.add_theme_color_override(st, DIM)
	for st: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, BONE)
	b.add_theme_color_override("font_disabled_color", Color(FAINT, 0.6))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var off := StyleBoxEmpty.new()
	off.content_margin_left = 20
	off.content_margin_right = 20
	off.content_margin_top = 7
	off.content_margin_bottom = 7
	var on := StyleBoxFlat.new()
	on.bg_color = Color(BLOOD, 0.20)
	on.border_color = BLOOD
	on.border_width_left = 3
	on.content_margin_left = 20
	on.content_margin_right = 20
	on.content_margin_top = 7
	on.content_margin_bottom = 7
	for st: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, off)
	for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	b.focus_entered.connect(func() -> void: Sound.play("ui_move", -14.0))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(func() -> void: Sound.play("ui_select", -8.0))
	return b


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func rule(color := Color(0.78, 0.6, 0.33, 0.35)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func fill(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


const KEYS := {"interact": "E", "light": "LMB", "heavy": "RMB", "dodge": "SPACE", "parry": "Q", "lock": "TAB", "heal": "R", "sprint": "SHIFT", "skills": "K", "quests": "J", "inventory": "I", "map": "M", "skip": "SPACE", "pause": "ESC", "ability_1": "1", "ability_2": "2", "ability_3": "3", "ability_4": "4", "move": "WASD"}
const PAD := {"interact": "A", "light": "RB", "heavy": "RT", "dodge": "B", "parry": "LB", "lock": "R3", "heal": "X", "sprint": "L3", "skills": "BACK", "quests": "BACK", "inventory": "BACK", "map": "BACK", "skip": "A", "pause": "START", "ability_1": "UP", "ability_2": "RIGHT", "ability_3": "DOWN", "ability_4": "LEFT", "move": "LS"}


static func key(action: String) -> String:
	return (PAD if Game.gamepad else KEYS).get(action, action)


## A key cap followed by words.
static func hint(action: String, words: String, size := 22) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	var s := box(Color(0.05, 0.05, 0.06, 0.9), 0, Color(BONE, 0.7))
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(label(key(action), size - 4, BONE, "text", 600))
	h.add_child(p)
	h.add_child(label(words, size))
	return h


## The four ability signs and a flask, drawn as lines so they stay sharp at any size.
static func sign(c: CanvasItem, id: String, at: Vector2, r: float, color: Color) -> void:
	var w := maxf(r * 0.10, 1.5)
	match id:
		"chain":
			for i in 3:
				var o := at + Vector2(-0.5 + i * 0.5, 0.5 - i * 0.5) * r
				c.draw_arc(o, r * 0.30, 0, TAU, 20, color, w, true)
		"ember":
			var pts := PackedVector2Array()
			for q: Vector2 in [Vector2(0, -0.9), Vector2(0.28, -0.38), Vector2(0.55, 0.02), Vector2(0.50, 0.50), Vector2(0.0, 0.85), Vector2(-0.50, 0.50), Vector2(-0.52, 0.08), Vector2(-0.26, -0.18), Vector2(-0.20, -0.50), Vector2(0, -0.9)]:
				pts.append(at + q * r)
			c.draw_polyline(pts, color, w, true)
			c.draw_polyline(PackedVector2Array([at + Vector2(0.0, 0.05) * r, at + Vector2(0.22, 0.42) * r, at + Vector2(0, 0.66) * r, at + Vector2(-0.2, 0.42) * r, at + Vector2(0, 0.05) * r]), color, w * 0.8, true)
		"frost":
			for i in 3:
				var d := Vector2.UP.rotated(i * PI / 3.0) * r * 0.85
				c.draw_line(at - d, at + d, color, w, true)
				for q: float in [-1.0, 1.0]:
					for a: float in [-0.6, 0.6]:
						c.draw_line(at + d * q * 0.55, at + d * q * 0.55 + d.normalized().rotated(a) * q * r * 0.30, color, w * 0.8, true)
		"hour":
			c.draw_arc(at, r * 0.80, 0.6, TAU - 0.6, 32, color, w, true)
			c.draw_arc(at + Vector2(r * 0.42, 0), r * 0.52, 1.05, TAU - 1.05, 24, color, w * 0.8, true)
			c.draw_line(at, at + Vector2(0, -r * 0.45), color, w, true)
		"flask":
			c.draw_polyline(PackedVector2Array([at + Vector2(-0.2, -0.85) * r, at + Vector2(-0.2, -0.3) * r, at + Vector2(-0.55, 0.25) * r, at + Vector2(-0.45, 0.8) * r, at + Vector2(0.45, 0.8) * r, at + Vector2(0.55, 0.25) * r, at + Vector2(0.2, -0.3) * r, at + Vector2(0.2, -0.85) * r]), color, w, true)
			c.draw_line(at + Vector2(-0.5, 0.3) * r, at + Vector2(0.5, 0.3) * r, color, w, true)
