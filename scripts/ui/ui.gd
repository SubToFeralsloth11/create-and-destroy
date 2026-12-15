class_name UI
## Shared look: theme, fonts, colours and small widget helpers.

const BG := Color("0e1116")
const PANEL := Color("161b22")
const PANEL2 := Color("1f2632")
const LINE := Color("2c3644")
const FG := Color("eef2f6")
const MUTED := Color("8b97a8")
const ACCENT := Color("ff8a2a")
const ACCENT2 := Color("ffd23e")
const GOOD := Color("3fd47a")
const BAD := Color("ff4d5e")
const BLUE := Color("4fb4ff")

static var _theme: Theme
static var _heavy: Font
static var _bold: Font

static func heavy() -> Font:
	if _heavy == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial"])
		f.font_weight = 900
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_heavy = f
	return _heavy

static func bold() -> Font:
	if _bold == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial"])
		f.font_weight = 700
		_bold = f
	return _bold

static func box(bg: Color, border := Color(0, 0, 0, 0), bw := 0, radius := 6, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = bold()
	t.default_font_size = 18
	t.set_color("font_color", "Label", FG)
	t.set_color("font_color", "Button", FG)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_stylebox("normal", "Button", box(PANEL2, LINE, 2, 6, 14))
	t.set_stylebox("hover", "Button", box(Color("2a3443"), ACCENT, 2, 6, 14))
	t.set_stylebox("pressed", "Button", box(ACCENT.darkened(0.2), ACCENT, 2, 6, 14))
	t.set_stylebox("disabled", "Button", box(Color("161b22"), LINE, 2, 6, 14))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), ACCENT2, 2, 6, 14))
	t.set_stylebox("panel", "PanelContainer", box(Color(PANEL, 0.96), LINE, 2, 10, 16))
	t.set_stylebox("panel", "Panel", box(Color(PANEL, 0.96), LINE, 2, 10, 16))
	t.set_stylebox("background", "ProgressBar", box(Color("0b0e13"), LINE, 1, 4, 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0), 0, 4, 0))
	t.set_stylebox("slider", "HSlider", box(Color("0b0e13"), LINE, 1, 4, 3))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, Color(0, 0, 0, 0), 0, 4, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT2, Color(0, 0, 0, 0), 0, 4, 3))
	t.set_stylebox("tab_selected", "TabBar", box(ACCENT, ACCENT, 0, 6, 14))
	t.set_stylebox("tab_unselected", "TabBar", box(PANEL2, LINE, 1, 6, 14))
	t.set_stylebox("tab_hovered", "TabBar", box(Color("2a3443"), ACCENT, 1, 6, 14))
	t.set_color("font_selected_color", "TabBar", Color("111"))
	t.set_color("font_unselected_color", "TabBar", FG)
	t.set_color("font_hovered_color", "TabBar", Color.WHITE)
	t.set_stylebox("panel", "TabContainer", box(Color(PANEL, 0.0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("normal", "CheckButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("hover", "CheckButton", box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("pressed", "CheckButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.2), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("grabber", "VScrollBar", box(LINE, Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, Color(0, 0, 0, 0), 0, 4, 2))
	_theme = t
	return t

static func label(text: String, size := 18, col := FG, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font:
		l.add_theme_font_override("font", font)
	return l

static func shadow(l: Label, px := 3) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", px)
	l.add_theme_constant_override("shadow_offset_y", px)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	return l

static func button(text: String, cb: Callable, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", heavy())
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	b.mouse_entered.connect(func(): Sfx.play("hover", null, -6.0))
	return b

static func bar(fill: Color, h := 10) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, h)
	p.max_value = 1.0
	p.step = 0.0
	p.add_theme_stylebox_override("fill", box(fill, Color(0, 0, 0, 0), 0, 3, 0))
	return p
