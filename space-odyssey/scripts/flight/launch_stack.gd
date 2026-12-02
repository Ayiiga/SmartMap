extends Node2D
## Draw in the original photo's coordinates so engine nozzles and jettisoned
## stages stay attached to the correct parts when the camera zooms or banks.

const Fleet = preload("res://scripts/rocket/fleet_catalog.gd")
const ROCKET = preload("res://assets/textures/heavy-lift-rocket.webp")
const PLUME = preload("res://assets/textures/rocket-plume.webp")
const BODY := Rect2(0, 0, 490, 783)
const LEFT_BOOSTER := Rect2(0, 261, 195, 522)
const RIGHT_BOOSTER := Rect2(295, 261, 195, 522)
const UPPER_STAGE := Rect2(0, 0, 490, 281)
const CORE_STAGE := Rect2(195, 281, 100, 502)

var rocket_id: String = Fleet.STARTER
var _texture: Texture2D = ROCKET
var _upper: Rect2 = UPPER_STAGE
var _core: Rect2 = CORE_STAGE
var _left: Rect2 = LEFT_BOOSTER
var _right: Rect2 = RIGHT_BOOSTER
var _left_nozzle: float = 160.0
var _right_nozzle: float = 327.0

var stage: int = 0
var separation_age: float = 3.0
var powered: bool = false
var throttle: float = 0.8
var clock: float = 0.0

func set_rocket(id: String) -> void:
	rocket_id = id if Fleet.MODELS.has(id) else Fleet.STARTER
	_texture = Fleet.portrait(rocket_id)
	var bounds: Array = Fleet.entry(rocket_id).get("stages", [])
	if bounds.is_empty():
		_upper = UPPER_STAGE
		_core = CORE_STAGE
		_left = LEFT_BOOSTER
		_right = RIGHT_BOOSTER
		_left_nozzle = 160.0
		_right_nozzle = 327.0
	else:
		var left_edge: float = bounds[0]
		var right_edge: float = bounds[1]
		var stage_cut: float = bounds[2]
		var booster_top: float = bounds[3]
		_upper = Rect2(left_edge, 0, right_edge - left_edge, stage_cut)
		_core = Rect2(left_edge, stage_cut, right_edge - left_edge, BODY.size.y - stage_cut)
		_left = Rect2(0, booster_top, left_edge, BODY.size.y - booster_top)
		_right = Rect2(right_edge, booster_top, BODY.size.x - right_edge, BODY.size.y - booster_top)
		_left_nozzle = bounds[4]
		_right_nozzle = bounds[5]
	queue_redraw()

func update_view(ship: TextureRect, current_stage: int, separation: float, engine_on: bool, power: float, time: float) -> void:
	position = ship.position + ship.size * 0.5
	rotation = ship.rotation
	scale = Vector2.ONE * minf(ship.size.x / BODY.size.x, ship.size.y / BODY.size.y)
	stage = current_stage
	separation_age = separation
	powered = engine_on
	throttle = power
	clock = time
	queue_redraw()

func _draw() -> void:
	var flicker: float = 1.0 + 0.09 * sin(clock * 35.0)
	if powered:
		_flame(Vector2(244, 781.0 if stage < 3 else _upper.end.y - 1.0), (250.0 if stage < 3 else 140.0) * throttle * flicker)
		if stage < 2:
			_flame(Vector2(_left_nozzle, 780), 175.0 * flicker)
			_flame(Vector2(_right_nozzle, 780), 175.0 * flicker)
	if stage < 2:
		_piece(BODY, Vector2.ZERO)
		return
	_piece(_upper, Vector2.ZERO)
	if stage == 2:
		_piece(_core, Vector2.ZERO)
	elif separation_age < 2.2:
		_piece(_core, Vector2(-65, 240) * separation_age, _fade())
	if stage == 2 and separation_age < 2.2:
		_piece(_left, Vector2(-155, 125) * separation_age, _fade())
		_piece(_right, Vector2(155, 125) * separation_age, _fade())

func _fade() -> Color:
	return Color(1.0, 1.0, 1.0, clampf(1.5 - separation_age * 0.68, 0.0, 1.0))

func _piece(source: Rect2, shift: Vector2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect_region(_texture, Rect2(source.position - BODY.size * 0.5 + shift, source.size), source, tint)

func _flame(nozzle: Vector2, length_px: float) -> void:
	var width: float = 62.0
	draw_texture_rect(PLUME, Rect2(nozzle - BODY.size * 0.5 - Vector2(width * 0.5, 5), Vector2(width, length_px)), false)
