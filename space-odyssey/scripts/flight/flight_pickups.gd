extends Control
## Optional, virtual flight rewards. Steering changes the craft lane; passing
## a beacon while aligned collects it once per career and destination.
const GATES: Array[float] = [14.0, 38.0, 64.0, 88.0]
const LANES: Array[float] = [-0.65, 0.65, -0.65, 0.65]
const TITLES: Array[String] = ["+25 COINS", "FUEL CELL", "+25 COINS", "+20 SCIENCE"]
var _lane: float = 0.0
var _target_index: int = -1
var _progress: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func advance(target: String, progress: float, axis: float, delta: float) -> String:
	_lane = move_toward(_lane, clampf(axis, -1.0, 1.0), delta * 3.0)
	_progress = progress
	_target_index = -1
	for index: int in range(GATES.size()):
		if progress > GATES[index] + 5.0 or GameState.flight_pickups.has("%s:%d" % [target, index]):
			continue
		_target_index = index
		break
	queue_redraw()
	if _target_index < 0:
		return ""
	var index: int = _target_index
	if absf(progress - GATES[index]) <= 5.0 and absf(_lane - LANES[index]) <= 0.27:
		if GameState.claim_flight_pickup(target, index):
			_target_index = -1
			queue_redraw()
			return TITLES[index]
	return ""

func _draw() -> void:
	if _target_index < 0:
		return
	var font: Font = ThemeDB.fallback_font
	var center: Vector2 = size * 0.5
	var half_width: float = size.x * 0.38
	var y: float = 42.0
	draw_style_box(_panel(), Rect2(Vector2.ZERO, size))
	draw_line(Vector2(center.x - half_width, y), Vector2(center.x + half_width, y), Color("738cac"), 2.0)
	var beacon: Vector2 = Vector2(center.x + LANES[_target_index] * half_width, y)
	var in_range: bool = absf(_progress - GATES[_target_index]) <= 5.0
	draw_circle(beacon, 12.0, Color("ffce53") if in_range else Color("987e44"))
	draw_arc(beacon, 16.0, 0.0, TAU, 32, Color("ffe9ab"), 2.0)
	var craft := Vector2(center.x + _lane * half_width, y + 22.0)
	draw_colored_polygon(PackedVector2Array([craft + Vector2(0,-10), craft + Vector2(-8,6), craft + Vector2(8,6)]), Color("8ce8ff"))
	var title: String = "%s · STEER %s · %d%%" % [TITLES[_target_index], "LEFT" if LANES[_target_index] < 0.0 else "RIGHT", int(GATES[_target_index])]
	draw_string(font, Vector2(8.0, 20.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, 14, Color("ffdf83"))

func _panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.06, 0.12, 0.82)
	box.set_corner_radius_all(9)
	return box
