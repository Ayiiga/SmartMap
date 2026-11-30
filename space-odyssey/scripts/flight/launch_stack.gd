extends Node2D
## Draw in the original photo's coordinates so engine nozzles and jettisoned
## stages stay attached to the correct parts when the camera zooms or banks.

const ROCKET = preload("res://assets/textures/heavy-lift-rocket.webp")
const PLUME = preload("res://assets/textures/rocket-plume.webp")
const BODY := Rect2(0, 0, 490, 783)
const LEFT_BOOSTER := Rect2(0, 261, 195, 522)
const RIGHT_BOOSTER := Rect2(295, 261, 195, 522)
const UPPER_STAGE := Rect2(0, 0, 490, 281)
const CORE_STAGE := Rect2(195, 281, 100, 502)

var stage: int = 0
var separation_age: float = 3.0
var powered: bool = false
var throttle: float = 0.8
var clock: float = 0.0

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
		_flame(Vector2(244, 781 if stage < 3 else 280), (250.0 if stage < 3 else 140.0) * throttle * flicker)
		if stage < 2:
			_flame(Vector2(160, 780), 175.0 * flicker)
			_flame(Vector2(327, 780), 175.0 * flicker)
	if stage < 2:
		_piece(BODY, Vector2.ZERO)
		return
	_piece(UPPER_STAGE, Vector2.ZERO)
	if stage == 2:
		_piece(CORE_STAGE, Vector2.ZERO)
	elif separation_age < 2.2:
		_piece(CORE_STAGE, Vector2(-65, 240) * separation_age, _fade())
	if stage == 2 and separation_age < 2.2:
		_piece(LEFT_BOOSTER, Vector2(-155, 125) * separation_age, _fade())
		_piece(RIGHT_BOOSTER, Vector2(155, 125) * separation_age, _fade())

func _fade() -> Color:
	return Color(1.0, 1.0, 1.0, clampf(1.5 - separation_age * 0.68, 0.0, 1.0))

func _piece(source: Rect2, shift: Vector2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect_region(ROCKET, Rect2(source.position - BODY.size * 0.5 + shift, source.size), source, tint)

func _flame(nozzle: Vector2, length_px: float) -> void:
	var width: float = 62.0
	draw_texture_rect(PLUME, Rect2(nozzle - BODY.size * 0.5 - Vector2(width * 0.5, 5), Vector2(width, length_px)), false)
