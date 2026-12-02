extends PanelContainer
## Briefing and celebration share a passive panel so flight controls stay available.
const UI = preload("res://scripts/ui/space_ui.gd")
const Catalog = preload("res://scripts/core/expedition_catalog.gd")
const MissionRange = preload("res://scripts/flight/mission_range.gd")
const COMPLETION_SECONDS: float = 4.5

var _headline: Label
var _detail: Label
var _timer: Timer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.26
	anchor_right = 0.78
	offset_top = 18
	var style: StyleBoxFlat = UI.panel_style()
	style.bg_color = Color(0.025, 0.055, 0.115, 0.96)
	style.border_color = Color("ffcf76")
	style.set_border_width_all(2)
	add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	add_child(content)
	_headline = UI.label("", 32, Color("ffda89"))
	_headline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var weight := FontVariation.new()
	weight.base_font = ThemeDB.fallback_font
	weight.variation_embolden = 0.7
	_headline.add_theme_font_override("font", weight)
	content.add_child(_headline)
	_detail = UI.label("", 20)
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_detail)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(hide)
	add_child(_timer)
	hide()

func brief(target: String) -> void:
	_headline.text = "EARTH TO %s" % Catalog.title(target).to_upper()
	var distance: String = MissionRange.grouped(MissionRange.ROUTE_KM[target])
	var goal: String = "Land and collect samples." if target in Catalog.SURFACE_DESTINATIONS else "Complete three flyby surveys."
	_detail.text = "%s km to cover · Estimated route\n%s" % [distance, goal]
	show()

func dismiss_briefing() -> void:
	hide()

func celebrate_arrival(target: String, landed: bool) -> void:
	var message: String = "You landed safely on %s." if landed else "You reached %s. Begin your survey."
	_celebrate(message % Catalog.title(target), 3.5)

func celebrate_completion(target: String) -> void:
	_celebrate("%s mission complete!" % Catalog.title(target), COMPLETION_SECONDS)

func _celebrate(message: String, seconds: float) -> void:
	offset_top = 104
	_headline.text = "✦  CONGRATULATIONS!  ✦"
	_detail.text = message
	show()
	_timer.start(seconds)
