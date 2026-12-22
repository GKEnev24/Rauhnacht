class_name Look
## Shared typography and panel styles.

const CREAM := Color("f6ead2")
const GOLD := Color("f0bf62")
const INK := Color("0b1224")
const DIM := Color("a9b6d0")

static var _fonts := {}


static func font(weight := 400, italic := false) -> SystemFont:
	var key := "%d%s" % [weight, italic]
	if not _fonts.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Constantia", "serif"])
		f.font_weight = weight
		f.font_italic = italic
		f.multichannel_signed_distance_field = false
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_fonts[key] = f
	return _fonts[key]


static func label(text: String, size: int, color := CREAM, weight := 400, italic := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, italic))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(color := Color(0.035, 0.055, 0.11, 0.86), border := Color(0.94, 0.75, 0.38, 0.55), margin := 28) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 14
	return s


static func button(text: String, size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(10)
	clear.content_margin_left = 22
	var on := StyleBoxFlat.new()
	on.bg_color = Color(0.94, 0.75, 0.38, 0.10)
	on.border_color = GOLD
	on.border_width_left = 3
	on.set_content_margin_all(10)
	on.content_margin_left = 22
	for st: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, clear)
	for st: String in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_entered.connect(func() -> void: Sound.play("ui_move", -8.0))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func() -> void: Sound.play("ui_select", -6.0))
	return b
