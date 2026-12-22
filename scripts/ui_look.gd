class_name UiLook
extends RefCounted
## The one look every screen shares: the full picture, few words, one gold thing to press.
## Sizes are points on a phone held sideways (852 x 393). fit() makes the canvas use those points everywhere.

const GOLD := Color("ffc04a")
const ON_GOLD := Color("1a1408")
const WHITE := Color.WHITE
const DARK := Color(0, 0, 0, 0.67)
const DIM := Color(0, 0, 0, 0.6)
const ALERT := Color("ff7a52")

const TITLE_FONT := "res://assets/fonts/Anton-Regular.ttf"
const TEXT_FONT := "res://assets/fonts/Montserrat-Regular.ttf"
const BOLD_FONT := "res://assets/fonts/Montserrat-SemiBold.ttf"
## Anton is wider and heavier than League Gothic: this brings its capitals to the same height.
const TITLE_SCALE := 0.70
const TEXT_SCALE := 0.88

static func title_font() -> Font: return load(TITLE_FONT)
static func text_font() -> Font: return load(TEXT_FONT)
static func bold_font() -> Font: return load(BOLD_FONT)

## How many real pixels one point takes on this window.
static func point_px(size: Vector2, dpr: float) -> float:
	var css := size / maxf(dpr, 0.5)
	var k := css.x / 390.0 if css.x < css.y else minf(css.x / 852.0, css.y / 393.0)
	return maxf(dpr, 0.5) * clampf(k, 0.8, 1.9)

static func fit(window: Window) -> void:
	var size := Vector2(window.size)
	if size.x < 1.0 or size.y < 1.0: return
	var want := Vector2i((size / point_px(size, DisplayServer.screen_get_scale())).round())
	if window.content_scale_size != want:
		window.content_scale_size = want

## Turning speed was tuned in steps of a 1920 x 1080 picture. This keeps it the same on every window.
static func look_scale(window: Window) -> float:
	return 1.0 / maxf(0.1, minf(window.size.x / 1920.0, window.size.y / 1080.0))

static func box(bg: Color, radius := 0, border := Color.TRANSPARENT, pad := Vector2.ZERO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 16 if radius > 20 else 6
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s

static func _type(c: Control, font: Font, size: float, colour: Color) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", roundi(size))
	c.add_theme_color_override("font_color", colour)

static func shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 5)

## Is this played with fingers? An iPad's browser says it is a Mac, and some laptops have a
## touchscreen, so the question is whether the main pointer is a finger.
static func by_touch() -> bool:
	var mobile := false
	for f in ["mobile", "ios", "android", "web_ios", "web_android"]: mobile = mobile or OS.has_feature(f)
	return is_touch(mobile, OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches", true)))

static func is_touch(mobile: bool, finger: bool) -> bool: return mobile or finger

static func title(text: String, size: float, colour := GOLD) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	_type(l, title_font(), size * TITLE_SCALE, colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func words(text: String, size: float, bold := false, colour := WHITE) -> Label:
	var l := Label.new()
	l.text = text
	_type(l, bold_font() if bold else text_font(), size * TEXT_SCALE, colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrapped(text: String, size: float, width: float, bold := false, colour := WHITE) -> Label:
	var l := words(text, size, bold, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

## Text in which the *starred* words are gold.
static func starred(size: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", text_font())
	r.add_theme_font_override("bold_font", bold_font())
	for k in ["normal_font_size", "bold_font_size"]:
		r.add_theme_font_size_override(k, roundi(size * TEXT_SCALE))
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	r.add_theme_constant_override("shadow_offset_x", 0)
	r.add_theme_constant_override("shadow_offset_y", 1)
	r.add_theme_constant_override("shadow_outline_size", 5)
	return r

static func star_code(text: String) -> String:
	var parts := text.split("*")
	if parts.size() != 3: return "[center]%s[/center]" % text
	return "[center]%s[color=#ffc04a][b]%s[/b][/color]%s[/center]" % [parts[0], parts[1], parts[2]]

## A line of text you can press. Rows are at least 44 points high, a thumb's width.
static func row(text: String, size: float, bold := false, colour := WHITE) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44.0
	_type(b, bold_font() if bold else text_font(), size * TEXT_SCALE, colour)
	b.add_theme_color_override("font_hover_color", GOLD if colour != GOLD else Color("ffdd9a"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD if colour != GOLD else Color("ffdd9a"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	return b

## The gold button. A page has one.
static func gold(text: String, size := 20.0) -> Button:
	var b := row(text, size, true, ON_GOLD)
	for c in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, ON_GOLD)
	b.custom_minimum_size.y = 48.0
	b.add_theme_stylebox_override("normal", box(GOLD, 24, Color.TRANSPARENT, Vector2(28, 6)))
	b.add_theme_stylebox_override("hover", box(Color("ffd07a"), 24, Color.TRANSPARENT, Vector2(28, 6)))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 24, WHITE, Vector2(28, 6)))
	b.add_theme_stylebox_override("pressed", box(Color("e0a02c"), 24, Color.TRANSPARENT, Vector2(28, 6)))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b

static func outlined(text: String, size := 17.0) -> Button:
	var b := row(text, size, true)
	b.add_theme_stylebox_override("normal", box(Color(0, 0, 0, 0.45), 22, Color(1, 1, 1, 0.65), Vector2(18, 6)))
	b.add_theme_stylebox_override("hover", box(Color(0, 0, 0, 0.6), 22, GOLD, Vector2(18, 6)))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 22, GOLD, Vector2(18, 6)))
	b.add_theme_stylebox_override("pressed", box(Color(1, 1, 1, 0.2), 22, GOLD, Vector2(18, 6)))
	b.add_theme_stylebox_override("disabled", box(Color(0, 0, 0, 0.35), 22, Color(1, 1, 1, 0.2), Vector2(18, 6)))
	return b

static func bar(width: float, colour := WHITE) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, 5)
	p.add_theme_font_size_override("font_size", 1)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.33)))
	p.add_theme_stylebox_override("fill", box(colour))
	return p

static func column(gap: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(gap))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v
