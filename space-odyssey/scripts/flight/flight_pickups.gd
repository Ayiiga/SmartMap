extends Control
## The beacon is drawn along the flight path, ahead of its alignment window.
const GATES: Array[float] = [14.0, 38.0, 64.0, 88.0, 35.0, 68.0]
const LANES: Array[float] = [-0.65, 0.65, -0.65, 0.65, 0.65, 0.65]
const TITLES: Array[String] = ["+25 COINS", "FUEL CELL", "+25 COINS", "+20 SCIENCE", "+25 COINS", "+20 SCIENCE"]
const COLORS: Array[Color] = [Color("ffce53"), Color("74eaff"), Color("ffce53"), Color("d8adff"), Color("ffce53"), Color("d8adff")]
var _lane: float = 0.0
var _target_index: int = -1
var _progress: float = 0.0
var _claimed_before: bool = false
var _orbital: bool = false
var _target: String = ""

const MissionRange = preload("res://scripts/flight/mission_range.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func advance(target: String, progress: float, axis: float, delta: float, orbital: bool = false) -> String:
	_orbital = orbital
	_target = target
	_lane = move_toward(_lane, clampf(axis, -1.0, 1.0), delta * 3.0)
	_progress = progress
	_target_index = -1
	for index: int in range(4 if orbital else 0, 6 if orbital else 4):
		if GameState.pickup_logged(target, index) or (not orbital and progress > GATES[index] + 5.0):
			continue
		if _target_index == -1 or absf(progress - GATES[index]) < absf(progress - GATES[_target_index]):
			_target_index = index
		if not orbital:
			break
	queue_redraw()
	if _target_index < 0:
		return ""
	var index: int = _target_index
	_claimed_before = GameState.flight_pickups.has("%s:%d" % [target, index])
	if absf(progress - GATES[index]) <= 5.0 and (orbital or absf(_lane - LANES[index]) <= 0.34):
		if GameState.claim_flight_pickup(target, index):
			_target_index = -1
			return "BEACON LOGGED" if _claimed_before else TITLES[index]
	return ""

func _draw() -> void:
	if _target_index < 0:
		return
	var index: int = _target_index
	var color: Color = COLORS[index]
	var gap: float = GATES[index] - _progress
	var beacon := Vector2(size.x * (0.5 if _orbital else 0.5 + LANES[index] * 0.30), size.y * lerpf(0.27, 0.58, 1.0 - clampf(absf(gap) / 28.0, 0.0, 1.0)))
	var active: bool = absf(gap) <= 5.0
	var radius: float = 30.0 if active else 23.0
	draw_circle(beacon, radius + 8.0, Color(0.015, 0.055, 0.12, 0.87))
	draw_arc(beacon, radius, 0.0, TAU, 32, color, 3.0, true)
	var glyph: String = ["¢", "F", "¢", "S", "¢", "S"][index]
	draw_string(ThemeDB.fallback_font, beacon + Vector2(-radius, 9), glyph, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 27, color)
	var direction: String = "STEER LEFT" if LANES[index] < 0.0 else "STEER RIGHT"
	if _orbital:
		direction = "FLY FORWARD" if gap >= 0.0 else "FLY BACK"
		var km: int = roundi(absf(gap) * MissionRange.FLYBY_KM[_target] / 100.0)
		direction += " · %s km" % MissionRange.grouped(km)
	var reward_label: String = TITLES[index]
	if _claimed_before:
		reward_label = "REPLAY BEACON"
	elif index == 1 and int(GameState.supplies.get("fuel_cell", 0)) >= 20:
		reward_label = "FUEL INVENTORY FULL"
	var title: String = "%s  ·  %s" % [reward_label, direction]
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22.0
	var label_x: float = clampf(beacon.x - width * 0.5, 8.0, size.x - width - 8.0)
	var label_y: float = beacon.y + radius + 14.0
	draw_rect(Rect2(label_x, label_y - 13, width, 26), Color(0.015, 0.055, 0.12, 0.91))
	draw_string(font, Vector2(label_x, label_y + 6), title, HORIZONTAL_ALIGNMENT_CENTER, width, 16, color)
