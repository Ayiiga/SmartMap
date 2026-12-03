extends RefCounted
## Reusable touch-friendly controls, local visual style; no plugins.
const SURFACE: Color = Color("142740")
const ACCENT: Color = Color("52b8ff")
const FG: Color = Color("f5f8ff")
const MUTED: Color = Color("b7c9db")

static func backdrop(root: Control) -> void:
	# Bundled user-supplied space artwork is available without internet.
	var photo: TextureRect = TextureRect.new()
	photo.texture = preload("res://assets/textures/earth-orbit.webp")
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(photo)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.015, 0.030, 0.075, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

static func label(text: String, font_size: int = 21, color: Color = FG) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, accent: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(205, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", FG)
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color("955e1b") if accent else SURFACE
	normal.border_color = Color("f6c46b") if accent else Color("3c608d")
	normal.set_border_width_all(2 if accent else 1)
	normal.set_corner_radius_all(14)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	b.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("b67c2a") if accent else Color("244663")
	b.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = hover.duplicate()
	pressed.bg_color = Color("6f4818")
	b.add_theme_stylebox_override("pressed", pressed)
	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.bg_color = Color("24303e")
	b.add_theme_stylebox_override("disabled", disabled)
	return b

static func panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style())
	return p

static func panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.060, 0.13, 0.84)
	style.border_color = Color("4b719b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(20)
	style.content_margin_left = 15.0
	style.content_margin_right = 15.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style

static func centered_page(root: Control, title: String, subtitle: String, max_width: float = 850.0) -> VBoxContainer:
	backdrop(root)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 35)
	margin.add_theme_constant_override("margin_right", 35)
	margin.add_theme_constant_override("margin_top", 25)
	margin.add_theme_constant_override("margin_bottom", 25)
	root.add_child(margin)
	var center: CenterContainer = CenterContainer.new()
	margin.add_child(center)
	var p: PanelContainer = panel()
	p.custom_minimum_size.x = minf(max_width, 960.0)
	center.add_child(p)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	col.add_child(label(title, 36))
	col.add_child(label(subtitle, 17, MUTED))
	return col

static func row() -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 15)
	return h

static func separator() -> HSeparator:
	var s: HSeparator = HSeparator.new()
	s.custom_minimum_size.y = 4
	return s

static func menu_frame(root: Control, title: String, back: Callable, back_text: String = "‹  Back") -> Dictionary:
	backdrop(root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % edge, 18)
	root.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	var top := panel()
	var top_style: StyleBoxFlat = panel_style()
	top_style.bg_color = Color("0c172b")
	top_style.content_margin_top = 8
	top_style.content_margin_bottom = 8
	top.add_theme_stylebox_override("panel", top_style)
	layout.add_child(top)
	var header := row()
	top.add_child(header)
	var go_back: Button = button(back_text)
	go_back.name = "MenuBack"
	go_back.custom_minimum_size = Vector2(108, 48)
	go_back.pressed.connect(back)
	header.add_child(go_back)
	if not title.is_empty():
		var heading: Label = menu_caption(title, 28)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(heading)

	var scroll := ScrollContainer.new()
	scroll.name = "MenuScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 10
	layout.add_child(scroll)
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = Color("6585a9")
	thumb.set_corner_radius_all(5)
	thumb.content_margin_left = 4
	thumb.content_margin_right = 4
	var scrollbar: VScrollBar = scroll.get_v_scroll_bar()
	scrollbar.add_theme_stylebox_override("grabber", thumb)
	scrollbar.add_theme_stylebox_override("grabber_highlight", thumb)
	scrollbar.add_theme_stylebox_override("grabber_pressed", thumb)

	var body := VBoxContainer.new()
	body.name = "MenuContent"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	return {"layout": layout, "header": header, "scroll": scroll, "body": body}

static func menu_grid(parent: Control, widest: int, min_column_width: float) -> GridContainer:
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	parent.add_child(grid)
	var fit := func() -> void:
		grid.columns = clampi(floori((parent.size.x + 12.0) / (min_column_width + 12.0)), 1, widest)
	parent.resized.connect(fit)
	fit.call()
	return grid

static func menu_image(texture: Texture2D, minimum: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = minimum
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


static func menu_caption(text: String, font_size: int, color: Color = FG) -> Label:
	var caption: Label = label(text, font_size, color)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	return caption
