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
		var v := FontVariation.new()
		v.base_font = file
		if kind in ["text", "italic"]:
			v.variation_opentype = {"wght": weight}
		if kind != "black":
			# Figures as tall as capitals, all of them
			v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
		_f[k] = v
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
	s.set_border_width_all(hair())
	s.set_content_margin_all(margin)
	return s


## The thinnest line that a small window still shows: one of its own pixels.
static func hair() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var k := tree.root.get_screen_transform().get_scale().y if tree else 1.0
	return clampi(ceili(1.0 / maxf(k, 0.1) - 0.05), 1, 3)


static func panel(margin := 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.03, 0.032, 0.038, 0.88), margin))
	p.draw.connect(corners.bind(p))
	return p


## Brass at the four corners of a panel.
static func corners(c: Control) -> void:
	for x: float in [0.0, 1.0]:
		for y: float in [0.0, 1.0]:
			var at := Vector2(x, y) * c.size
			var into := Vector2(1.0 - 2.0 * x, 1.0 - 2.0 * y)
			c.draw_line(at, at + Vector2(18 * into.x, 0), BRASS, 2.0)
			c.draw_line(at, at + Vector2(0, 18 * into.y), BRASS, 2.0)


static func diamond(c: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), color)


## A dark breath behind words that stand on the open picture, so that they can be read on snow.
static func soft() -> Texture2D:
	if not _f.has("soft"):
		var t := GradientTexture2D.new()
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.gradient = Gradient.new()
		t.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		t.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.80), Color(0, 0, 0, 0.68), Color(0, 0, 0, 0.26), Color(0, 0, 0, 0.0)])
		_f["soft"] = t
	return _f["soft"]


## The light on a chosen line: strong at its beginning and gone at its end, or strongest in the middle.
static func glow(center := false) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	var k := "glow%s" % center
	if not _f.has(k):
		var t := GradientTexture2D.new()
		t.width = 512
		t.height = 4
		t.gradient = Gradient.new()
		t.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0] if center else [0.0, 0.008, 0.009, 1.0])
		t.gradient.colors = PackedColorArray([Color(BLOOD, 0.0), Color(BLOOD, 0.55), Color(BLOOD, 0.0)] if center else [BLOOD, BLOOD, Color(BLOOD, 0.50), Color(BLOOD, 0.0)])
		_f[k] = t
	s.texture = _f[k]
	return s


static func button(text: String, size := 30, center := false) -> Button:
	var b := Button.new()
	b.text = text
	return dress(b, size, center)


static func dress(b: Button, size: int, center := false, kind := "caps") -> Button:
	b.add_theme_font_override("font", font(kind))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("bdb5a5"))
	for st: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, BONE)
	b.add_theme_color_override("font_disabled_color", Color(FAINT, 0.6))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var off := StyleBoxEmpty.new()
	var on := glow(center)
	for st: StyleBox in [off, on]:
		st.content_margin_left = 20
		st.content_margin_right = 20
		st.content_margin_top = 7
		st.content_margin_bottom = 7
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


## A thin bar in place of the grey one.
static func scroll(c: ScrollContainer) -> void:
	var bar := c.get_v_scroll_bar()
	for st: Array in [["scroll", Color(BONE, 0.07)], ["grabber", Color(BRASS, 0.55)], ["grabber_highlight", BRASS], ["grabber_pressed", BRASS]]:
		var b := StyleBoxFlat.new()
		b.bg_color = st[1]
		b.content_margin_left = 2
		b.content_margin_right = 2
		bar.add_theme_stylebox_override(st[0], b)


## A line that ends in nothing on both sides, with a diamond in its middle.
static func ornament(wide := 420.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(wide, 16)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var m := c.size / 2.0
		for q: float in [-1.0, 1.0]:
			c.draw_polyline_colors(PackedVector2Array([m + Vector2(q * 14, 0), m + Vector2(q * wide / 2, 0)]), PackedColorArray([Color(BRASS, 0.9), Color(BRASS, 0.0)]), 1.5, true)
		diamond(c, m, 5.0, BRASS))
	return c


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func wide(w: float) -> Control:
	var c := gap(0)
	c.custom_minimum_size.x = w
	return c


static func rule(color := Color(0.78, 0.6, 0.33, 0.35)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, hair())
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
	h.add_child(cap(key(action), size - 4))
	h.add_child(label(words, size))
	return h


static func cap_box() -> StyleBoxFlat:
	var s := box(Color(0.05, 0.05, 0.06, 0.92), 0, Color(BONE, 0.65))
	s.border_width_bottom = 3
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.set_corner_radius_all(5)
	return s


static func cap(words: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", cap_box())
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(words, size, BONE, "text", 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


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
