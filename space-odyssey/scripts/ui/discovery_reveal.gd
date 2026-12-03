extends PanelContainer
const UI = preload("res://scripts/ui/space_ui.gd")
const Catalog = preload("res://scripts/core/expedition_catalog.gd")
var _image: TextureRect
var _title: Label
var _timer: Timer

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.panel_style())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -167
	offset_right = 167
	offset_top = -102
	offset_bottom = 105
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_image = TextureRect.new()
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.custom_minimum_size.y = 122
	content.add_child(_image)
	_title = UI.label("", 20, Color("ffd477"))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_title)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 1.8
	add_child(_timer)
	_timer.timeout.connect(hide)
	hide()

func show_discovery(target: String, index: int) -> void:
	_image.texture = Catalog.texture(target, index)
	_title.text = "%s DISCOVERY\n%s" % [Catalog.rarity(index), Catalog.discovery(target, index)[0]]
	_title.modulate = [Color.WHITE, Color("a6deff"), Color("e7aaff")][index]
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	show()
	_timer.start()
