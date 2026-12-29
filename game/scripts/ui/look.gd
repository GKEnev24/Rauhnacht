class_name Look
## One typographic and colour system for every screen: ink, bone, blood and a little brass.

const BONE := Color("e6dfd0")
const DIM := Color("a39c8e")
const FAINT := Color("6d675d")
const BLOOD := Color("b3241c")
const BRASS := Color("c79a55")
const FROST := Color("8fc4e6")
const INK := Color("08090b")

## What is written on parchment and on gold leaf.
const INKED := Color("2b1b0f")
const PALE := Color("67553b")
## The names of things, and whatever else shall shine.
const GOLD := Color("f4cf7a")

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


## A carved or painted piece; tools/make_carving.py makes them.
static func piece(id: String) -> Texture2D:
	var k := "piece_" + id
	if not _f.has(k):
		_f[k] = load("res://assets/carving/%s.png" % id)
	return _f[k]


## A piece that is stretched in its middle only: edge says how wide its rim is, sideways and upwards.
static func slab(id: String, edge: Vector2, margin := 0.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = piece(id)
	for q: Array in [[SIDE_LEFT, edge.x], [SIDE_RIGHT, edge.x], [SIDE_TOP, edge.y], [SIDE_BOTTOM, edge.y]]:
		s.set_texture_margin(q[0], q[1])
		s.set_content_margin(q[0], margin)
	return s


## Cloth or parchment in a gilded frame, behind whatever stands on it.
static func ground(c: Control, what := "cloth", frame := "frame_thin") -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_texture_rect(piece(what), r.grow(-3), true)
	if frame != "":
		c.draw_style_box(slab(frame, Vector2(28, 28) if frame == "frame_thin" else Vector2(56, 56)), r)


## Words on parchment: dark, and without the shadow that they need on a picture.
static func ink(l: Label, color := INKED) -> Label:
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l


## The thinnest line that a small window still shows: one of its own pixels.
static func hair() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var k := tree.root.get_screen_transform().get_scale().y if tree else 1.0
	return clampi(ceili(1.0 / maxf(k, 0.1) - 0.05), 1, 3)


static func panel(margin := 28, what := "cloth", frame := "frame_thin") -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(maxi(margin, 18))
	p.add_theme_stylebox_override("panel", s)
	p.draw.connect(ground.bind(p, what, frame))
	return p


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


## The same for all that stands along the upper edge: one even shade instead of a patch behind every word.
static func brow() -> Texture2D:
	if not _f.has("brow"):
		var t := GradientTexture2D.new()
		t.width = 4
		t.height = 128
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
		t.gradient = Gradient.new()
		t.gradient.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
		t.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.0)])
		_f["brow"] = t
	return _f["brow"]


## Gold leaf under a chosen line: torn at its ends, or cut like the hinges of a chest under a word that stands in the middle.
static func glow(center := false) -> StyleBoxTexture:
	return slab("fleur", Vector2(30, 6)) if center else slab("leaf", Vector2(16, 8))


static func button(text: String, size := 30, center := false) -> Button:
	var b := Button.new()
	b.text = text
	return dress(b, size, center)


static func dress(b: Button, size: int, center := false, kind := "caps") -> Button:
	b.add_theme_font_override("font", font(kind))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("bdb5a5"))
	for st: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INKED)
	b.add_theme_color_override("font_disabled_color", Color(FAINT, 0.6))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var off := StyleBoxEmpty.new()
	var on := glow(center)
	for st: StyleBox in [off, on]:
		st.content_margin_left = 34 if center else 22
		st.content_margin_right = 34 if center else 22
		st.content_margin_top = 7
		st.content_margin_bottom = 7
	for st: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, off)
	for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	b.focus_entered.connect(func() -> void: Sound.play("ui_move", -14.0))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and not b.has_meta("stays"):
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


const PAD := {"sneak": "LS", "interact": "A", "light": "RB", "heavy": "RT", "dodge": "B", "parry": "LB", "lock": "R3", "heal": "X", "aim": "LT", "stow": "Y", "sprint": "L3", "skills": "BACK", "quests": "BACK", "inventory": "BACK", "map": "BACK", "skip": "A", "pause": "START", "ability_1": "UP", "ability_2": "RIGHT", "ability_3": "DOWN", "ability_4": "LEFT", "move": "LS"}


static func key(action: String) -> String:
	if Game.gamepad:
		return PAD.get(action, action)
	if action == "move":
		var four := ["forward", "left", "back", "right"].map(func(a: String) -> String: return key_name(Game.keys[a]))
		return "ARROWS" if four.all(func(k: String) -> bool: return k.ends_with(" ARROW")) else ("" if four.all(func(k: String) -> bool: return k.length() == 1) else " ").join(four)
	return key_name(Game.keys[action]) if Game.keys.has(action) else {"skip": "SPACE", "pause": "ESC"}.get(action, action)


## What stands on a key of this keyboard, or on a mouse button.
static func key_name(code: int) -> String:
	if code < 0:
		return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_XBUTTON1: "MOUSE 4", MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}.get(-code, "?")
	# The letter of the player's own layout, if the fonts have it
	var local := DisplayServer.keyboard_get_keycode_from_physical(code as Key)
	var k := OS.get_keycode_string(local if local > 32 and local < 127 else code as Key).to_upper()
	return {"UP": "UP ARROW", "DOWN": "DOWN ARROW", "LEFT": "LEFT ARROW", "RIGHT": "RIGHT ARROW", "CAPSLOCK": "CAPS"}.get(k, k.replace("KP ", "NUM "))


## A key cap followed by words.
static func hint(action: String, words: String, size := 22, last := false) -> HBoxContainer:
	return hint_key(key(action), words, size, last)


## last: the key stands behind the words, for what is written at the right edge.
static func hint_key(k: String, words: String, size := 22, last := false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(cap(k, size - 4))
	if words != "":
		h.add_child(label(words, size))
	if last:
		h.alignment = BoxContainer.ALIGNMENT_END
		h.move_child(h.get_child(0), -1)
	return h


## The keys of a technique in order: held together with the first, or one after another.
static func keys_of(actions: Array, size := 18, held := true, paper := false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in actions.size():
		if i > 0:
			h.add_child(label("+" if held and actions[0] in ["parry", "sprint"] else "›", size + 4, DIM) if not paper else ink(label("+" if held and actions[0] in ["parry", "sprint"] else "›", size + 4)))
		h.add_child(cap(key(actions[i]), size))
	return h


## A button as a word in a sentence.
static func said(action: String) -> String:
	var k := key(action)
	return {"LMB": "the left mouse button", "RMB": "the right mouse button", "MMB": "the mouse wheel"}.get(k, k if Game.gamepad else k.capitalize())


const FACE := {"A": Color("8fbf6a"), "B": Color("dc6a55"), "X": Color("7fb0e0"), "Y": Color("e0bd55")}
const DRAWN := {"LMB": "mouse_l", "RMB": "mouse_r", "MMB": "mouse_m", "UP": "pad_up", "RIGHT": "pad_right", "DOWN": "pad_down", "LEFT": "pad_left"}


static func cap(k: String, size := 18) -> Control:
	var c := Control.new()
	var h := size * 1.55
	c.custom_minimum_size = Vector2(key_width(k, h), h)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: draw_key(c, k, c.size / 2.0, h))
	return c


const STICKS := ["LS", "RS", "L3", "R3"]


## pad: letters are the coloured buttons of a gamepad, not keys.
static func key_width(k: String, h: float, pad := Game.gamepad) -> float:
	if DRAWN.has(k) or FACE.has(k) and pad or k in STICKS:
		return h
	return maxf(font("text", 600).get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.64)).x + h * 0.62, h)


## One button, h high: mouse and cross as pictures, face buttons and sticks round, everything else a cap with its name.
static func draw_key(c: CanvasItem, k: String, at: Vector2, h: float, a := 1.0, pad := Game.gamepad) -> void:
	var f := font("text", 600)
	var size := int(h * 0.64)
	var dark := Color(0.03, 0.03, 0.035, 0.92 * a)
	var w := key_width(k, h, pad)
	var words := k
	var color := Color(BONE, a)
	if DRAWN.has(k):
		c.draw_circle(at, h * 0.56, Color(dark, 0.7 * a), true, -1, true)
		Look.sign(c, DRAWN[k], at, h * 0.52, color)
		return
	if FACE.has(k) and pad or k in STICKS:
		color = Color(FACE.get(k, BONE), a)
		words = k.left(1)
		c.draw_circle(at, h * 0.5, dark, true, -1, true)
		c.draw_arc(at, h * 0.5 - 1.0, 0, TAU, 40, color, 2.0, true)
		if k.ends_with("S"):
			for i in 4:
				var d := Vector2.UP.rotated(i * PI / 2)
				c.draw_colored_polygon(PackedVector2Array([at + d * h * 0.48, at + d * h * 0.34 + d.orthogonal() * h * 0.10, at + d * h * 0.34 - d.orthogonal() * h * 0.10]), color)
			size = int(h * 0.56)
		elif k.ends_with("3"):
			# Pressed in
			c.draw_arc(at, h * 0.36, 0, TAU, 32, Color(color, 0.6 * a), 1.5, true)
			size = int(h * 0.56)
	else:
		var r := Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h))
		color = Color(INKED, a)
		if h < 30.0:
			# Too small for the carved one: its shape in plain strokes
			c.draw_rect(r.grow(1.5), Color(0.05, 0.04, 0.03, 0.9 * a))
			c.draw_rect(r, Color(0.52, 0.48, 0.41, a))
			c.draw_rect(Rect2(r.position, Vector2(w, h * 0.86)), Color(0.89, 0.87, 0.80, a))
			size = int(h * 0.74)
		else:
			var s := slab("key", Vector2(11, 11))
			s.modulate_color = Color(1, 1, 1, a)
			c.draw_style_box(s, r)
		at.y -= h * 0.06
	c.draw_string(f, at + Vector2(-w / 2.0, (f.get_ascent(size) - f.get_descent(size)) / 2.0), words, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)


## The icons are white and take the colour they are given. tools/make_icons.py draws them.
static func icon(id: String) -> Texture2D:
	# Held here: a picture that only a drawing uses would be let go before it is shown
	if _icons.is_empty():
		for f in ResourceLoader.list_directory("res://assets/icons"):
			var n := f.get_basename()
			if f.ends_with(".png") and not Press.made(n) in ["", "paint"]:
				var img: Image = load("res://assets/icons/" + f).get_image()
				img.decompress()
				_icons[n] = ImageTexture.create_from_image(img)
		Press.run.call_deferred(_icons)
	if _icons.has(id):
		return _icons[id]
	var k := "icon_" + id
	if not _f.has(k):
		_f[k] = load("res://assets/%s/%s.png" % ["goods" if painted(id) else "icons", id])
	return _f[k]


## Whether there is a painting of it, which needs no shield behind it and may be larger.
static func painted(id: String) -> bool:
	return Press.made(id) == "paint"


## Bone, brass and grey only say how bright an icon with a colour of its own is; a real colour, like red for danger, still tints it.
static func lit(id: String, color: Color) -> Color:
	if Press.made(id) == "" or color.s > 0.66:
		return color
	var v := minf(color.v * 1.12, 1.0)
	return Color(v, v, v, color.a)


static var _icons := {}


static func sign(c: CanvasItem, id: String, at: Vector2, r: float, color: Color) -> void:
	c.draw_texture_rect(icon(id), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, lit(id, color))


static func pic(id: String, size: float, color := BONE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.self_modulate = lit(id, color)
	return t


## A sign on a shield, for the head of a page. color says how bright the sign is.
static func medal(id: String, size := 104.0, color := BONE, field := "great_blue") -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_texture_rect(piece(field), Rect2(c.size.x / 2 - size * 0.418, 0, size * 0.836, size), false)
		Look.sign(c, id, Vector2(c.size.x / 2, size * 0.45), size * 0.27, color))
	return c


## A small shield with a sign on it, that stands with its middle at a place.
static func pin(c: CanvasItem, at: Vector2, r: float, id: String, field: Color, sign_ := BONE) -> void:
	c.draw_texture_rect(piece("pin_white"), Rect2(at - Vector2(r, r * 1.08), Vector2(r * 2.0, r * 2.3)), false, field)
	Look.sign(c, id, at, r * 0.64, sign_)


## Puts an icon before the words of a button.
static func mark(b: Button, id: String, size := 30, color := BRASS) -> Button:
	b.icon = icon(id)
	b.add_theme_constant_override("icon_max_width", size)
	b.add_theme_constant_override("h_separation", 16)
	b.add_theme_color_override("icon_normal_color", lit(id, color))
	for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_color_override("icon_%s_color" % st, INKED if Press.made(id) == "" else (Color.WHITE if painted(id) else Color("6e5a3c")))   # dark on the gold leaf
	b.add_theme_color_override("icon_disabled_color", Color(FAINT, 0.6))
	return b


