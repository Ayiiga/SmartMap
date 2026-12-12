extends Control
## GigaOrbit photograph-led 2.5D Earth-to-Moon mission.
## Real touch controls, simulated flight, checkpoints, EVA and GameState economy.
## Source photographs are bundled locally; camera motion comes from parallax and scale.
const Message = preload("res://scripts/ui/flight_message.gd")
const Fleet = preload("res://scripts/rocket/fleet_catalog.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")
const Flight = preload("res://scripts/flight/photo_flight.gd")
const LaunchStack = preload("res://scripts/flight/launch_stack.gd")
const MissionFlag = preload("res://scripts/world/mission_flag.gd")
const MissionRange = preload("res://scripts/flight/mission_range.gd")
const MissionRadio = preload("res://scripts/flight/mission_radio.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")
const UI = preload("res://scripts/ui/space_ui.gd")
const FLIGHT_STICK = preload("res://scripts/flight/flight_stick.gd")
const LAUNCH_PHOTO = Flight.LAUNCHPAD
const ORBIT_PHOTO = preload("res://assets/textures/earth-orbit.webp")
const LUNAR_PHOTO = preload("res://assets/textures/moon-surface.webp")
const ROCKET_SPRITE = Flight.HEAVY_LIFT
const DEEP_SPACE = preload("res://assets/textures/cislunar-starfield.webp")
const COURSE_DISPLAY = preload("res://scripts/flight/photo_course.gd")
const PICKUP_DISPLAY = preload("res://scripts/flight/flight_pickups.gd")
const ROCKET_PLUME = preload("res://assets/textures/rocket-plume.webp")
const MOON_DISC = preload("res://assets/textures/moon-disc.webp")
const ORBITER = preload("res://assets/textures/orbital-craft.webp")
const EVA_AVATAR = preload("res://assets/textures/eva-suit.webp")
const EVA_ROVER = preload("res://assets/textures/moon-rover.webp")
const Catalog = preload("res://scripts/core/expedition_catalog.gd")
const Reveal = preload("res://scripts/ui/discovery_reveal.gd")
const EVA_ANTENNA = preload("res://assets/textures/eva-antenna.webp")
const LANDER_PHOTO = preload("res://assets/textures/lunar-lander.webp")
const TOUCHDOWN_DUST = preload("res://assets/textures/lunar-touchdown-dust.webp")
const CHECKPOINT_PATH: String = "user://gigaorbit_photo_checkpoint_v1.json"
const STAGES: Array[String] = ["launch", "transfer", "landing", "explore", "complete"]
const BURN_GATES: Array[float] = [26.0, 57.0, 83.0]
const ALIGNMENT: float = 0.22
const SAMPLES: Array[float] = [22.0, 48.0, 76.0]
const CAMERA_MODES: Array[String] = ["chase", "cockpit", "external", "wide"]
var _phase: String = "launch"
var _running: bool = false
var _paused: bool = false
var _braking: bool = false
var _touch_buttons: Array[Button] = []
var _native_brake_finger: int = -1
var _pause_toggle: Button
var _flight_stick: Control
var _camera_save_timer: Timer
var _gear: bool = false
var _rover: bool = false
var _rover_velocity: float = 0.0
var _rover_heading: float = 1.0
var _sampling: float = 0.0
var _sampling_index: int = -1
var _touchdown_grade: String = ""
var _steer: Vector2 = Vector2.ZERO
var _throttle: float = 0.80
var _fuel: float = 100.0
var _hull: float = 100.0
var _altitude: float = 0.0
var _speed: float = 0.0
var _distance: float = 0.0
var _transfer_rate: float = 0.0
var _payout: String = ""
var _course_error: Vector2 = Vector2.ZERO
var _course_burns: int = 0
var _burn_flash: float = 0.0
var _descent: float = 5.8
var _offset: float = 12.0
var _eva_x: float = 0.0
var _samples: Array[bool] = [false, false, false]
var _eva_mission: String = "samples"
var _flag_planted: bool = false
var _comm_repaired: bool = false
var _pause_page: String = "main"
var _timer: float = 0.0
var _last_saved: float = 0.0
var _launch_stack := LaunchStack.new()
var _rocket_id: String = Fleet.STARTER
var _rocket_profile: Dictionary
var _mission_flag := MissionFlag.new()
var _radio := MissionRadio.new()
var _separated_at: float = -10.0
var _ascent_stage: int = -1
var _touchdown_display: float = 0.0
var _notice_timer: float = 0.0
var _parallax: TextureRect
var _near_layer: TextureRect
var _photo_ship: TextureRect
var _destination: TextureRect
var _avatar: TextureRect
var _antenna: TextureRect
var _lander: TextureRect
var _touchdown_dust: TextureRect
var _transfer_plume: TextureRect
var _course_display: Control
var _pickup_display: Control
var _next_destination: String = ""
var _next_delay: float = Message.COMPLETION_SECONDS
var _flight_message: Message
var _transitioning: bool = false
var _landing_plume: TextureRect
var _reveal: PanelContainer
var _attempt_discoveries: int = 0
var _run_id: String = "%s-%s" % [Time.get_unix_time_from_system(), randi()]
var _rocks: Array[TextureRect] = []
var _marker: Label
var _hud: Label
var _objective: Label
var _notice: Label
var _action: Button
var _secondary: Button
var _brake_button: Button
var _camera_button: Button
var _zoom_in_button: Button
var _zoom_out_button: Button
var _pause_dialog: PanelContainer
var _panel_text: Label
var _pause_actions: VBoxContainer
var _control_root: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_save_timer = Timer.new()
	_camera_save_timer.one_shot = true
	_camera_save_timer.wait_time = 0.35
	add_child(_camera_save_timer)
	_camera_save_timer.timeout.connect(GameState.save_local)
	_rocket_id = GameState.active_rocket
	add_child(_radio)
	_build_photo()
	_build_interface()
	if GameState.current_mission == "photo_fresh_launch":
		_save_checkpoint()
	else:
		_restore_checkpoint()
	# Explicitly selected Moon transfer uses 2.5D photography, never the
	# legacy transfer scene's blue/white mesh spheres.
	if GameState.current_mission == "photo_transfer_moon":
		_phase = "transfer"
		_running = false
		_distance = 0.0
		_course_burns = 0
		_course_error = Vector2(-0.50, -0.32)
		_fuel = 100.0
		_throttle = 0.80
		_altitude = 0.0
	# Returning to lunar EVA from Mission Control skips the completed flight,
	# but only after a genuinely successful Moon landing.
	if GameState.current_mission == "eva_moon" and bool(GameState.completed_planets.get("moon", false)):
		_phase = "explore"
		_running = false
		_eva_x = 0.0
		_flag_planted = _flag_planted or "Lunar Flag Explorer" in GameState.badges
	_rocket_profile = Fleet.entry(_rocket_id)
	_launch_stack.set_rocket(_rocket_id)
	if _phase == "launch" and _altitude < 1.0:
		_flight_message.brief("moon")
	_refresh_photo()
	_refresh_interface()
	GameState.current_mission = "photo_earth_moon"
	GameState.active_session = true
	GameState.has_started = true
	GameState.save_local()

func _build_photo() -> void:
	_parallax = TextureRect.new()
	_parallax.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parallax.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_parallax.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_parallax)
	_near_layer = TextureRect.new()
	_near_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_near_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_near_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_near_layer.modulate = Color(1, 1, 1, 0.10)
	add_child(_near_layer)
	_destination = _foreground(MOON_DISC)
	_transfer_plume = _foreground(ROCKET_PLUME)
	_transfer_plume.modulate = Color(0.62, 0.83, 1.0, 0.9)
	_photo_ship = _foreground(ROCKET_SPRITE)
	add_child(_launch_stack)
	_landing_plume = _foreground(ROCKET_PLUME)
	_landing_plume.modulate = Color(0.57, 0.78, 1.0, 0.88)
	_touchdown_dust = _foreground(TOUCHDOWN_DUST)
	_lander = _foreground(LANDER_PHOTO)
	for i: int in range(SAMPLES.size()):
		_rocks.append(_foreground(Catalog.texture("moon", i)))
	_antenna = _foreground(EVA_ANTENNA)
	add_child(_mission_flag)
	_avatar = _foreground(EVA_AVATAR)
	_marker = Label.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.text = "◎  SAFE LANDING ZONE"
	_marker.add_theme_color_override("font_color", Color("f3cf72"))
	_marker.add_theme_font_size_override("font_size", 22)
	_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marker.add_theme_color_override("font_shadow_color", Color.BLACK)
	_marker.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_marker)
	_marker.visible = false
	resized.connect(_fit_photo)
	_fit_photo()

func _foreground(texture: Texture2D) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = texture
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.hide()
	add_child(layer)
	return layer

func _fit_photo() -> void:
	if _parallax == null:
		return
	var view_size: Vector2 = get_viewport_rect().size
	var zoom: float = clampf(float(GameState.settings.get("camera_zoom", 1.0)), 0.85, 1.7)
	var mode: String = str(GameState.settings.get("camera_mode", "chase"))
	if mode == "wide":
		zoom *= 0.90
	elif mode == "cockpit":
		zoom *= 1.12
	_parallax.size = view_size * maxf(1.08, 1.30 * zoom)
	_near_layer.size = view_size * maxf(1.10, 1.38 * zoom)
	_photo_ship.size = Vector2(view_size.y * 0.62, view_size.y * 0.65) * zoom
	_photo_ship.pivot_offset = _photo_ship.size * 0.5
	_photo_ship.visible = _phase == "launch" or (_phase == "transfer" and mode != "cockpit")
	_lander.visible = _phase in ["landing", "explore"]
	_destination.visible = _phase == "transfer"
	_lander.size = Vector2(view_size.y * 0.42, view_size.y * 0.38) * zoom
	_lander.pivot_offset = _lander.size * 0.5
	_touchdown_dust.size = Vector2(view_size.y * 0.53, view_size.y * 0.17) * zoom
	_touchdown_dust.pivot_offset = _touchdown_dust.size * 0.5
	_transfer_plume.size = Vector2(view_size.y * 0.09, view_size.y * 0.16) * zoom
	_landing_plume.size = Vector2(view_size.y * 0.080, view_size.y * 0.18) * zoom
	for rock: TextureRect in _rocks:
		rock.size = Vector2(view_size.y * 0.12, view_size.y * 0.12) * zoom
	_avatar.size = Vector2(view_size.y * 0.44, view_size.y * 0.34) * zoom
	_antenna.size = Vector2(view_size.y * 0.30, view_size.y * 0.28) * zoom
	_transfer_plume.visible = _phase == "transfer" and _burn_flash > 0.0 and _running and _photo_ship.visible and not _paused
	_landing_plume.visible = _phase == "landing" and _running and not _paused and _fuel > 0.0
	_update_eva_art()
	_move_photo()

func _move_photo() -> void:
	if _parallax == null:
		return
	var v: Vector2 = get_viewport_rect().size
	var drift: Vector2 = Vector2(-_steer.x * 14.0, -_steer.y * 7.0)
	if _phase == "launch":
		var available_pan: float = maxf(0.0, (_parallax.size.y - v.y) * 0.40)
		drift.y += available_pan * clampf(_altitude / 21000.0, 0.0, 1.0)
	var forward: float = sin(_timer * 0.23) * 5.0
	# The user moves through the lunar scene, not merely a counter increasing
	# against a completely frozen photograph. Restrict pans to the source image.
	var travel_ratio: float = clampf(_eva_x / 100.0, 0.0, 1.0)
	var far_pan: float = (_parallax.size.x - v.x) * 0.43 * (1.0 - 2.0 * travel_ratio) if _phase == "explore" else 0.0
	var near_pan: float = (_near_layer.size.x - v.x) * 0.43 * (1.0 - 2.0 * travel_ratio) if _phase == "explore" else 0.0
	_parallax.position = -( _parallax.size - v ) * 0.5 + drift + Vector2(forward + far_pan, 0)
	_near_layer.position = -(_near_layer.size - v) * 0.5 + drift * 2.2 + Vector2(-forward * 1.2 + near_pan * 0.65, 0)
	var mode: String = str(GameState.settings.get("camera_mode", "chase"))
	var ship_x: float = 0.49 if mode != "external" else 0.68
	var ascent: float = pow(clampf(_altitude / 120000.0, 0.0, 1.0), 0.4)
	var ship_y: float = lerpf(0.59, 0.34, ascent) if _phase == "launch" else lerpf(0.53, 0.38, _distance / 100.0)
	_photo_ship.rotation = (_steer.x * 0.13) if _phase == "launch" else (0.14 - 0.29 * _distance / 100.0 + _steer.x * 0.23)
	var displacement: Vector2 = _course_error * (v.y * 0.092) if _phase == "transfer" else Vector2(_steer.x * 28.0, 0.0)
	_photo_ship.position = Vector2(v.x * ship_x, v.y * ship_y) - _photo_ship.size * 0.5 + displacement
	_transfer_plume.position = _photo_ship.position + _photo_ship.size * Vector2(0.71, 0.59)
	_transfer_plume.rotation = _photo_ship.rotation - 0.95
	_transfer_plume.visible = _phase == "transfer" and _burn_flash > 0.0 and _running and _photo_ship.visible and not _paused
	if is_instance_valid(_course_display):
		_course_display.position = Vector2(v.x * 0.36, v.y * 0.54) - _course_display.size * 0.5
	var apparent_size: float = v.y * lerpf(0.10, 0.70, pow(_distance / 100.0, 1.7))
	_destination.size = Vector2(apparent_size, apparent_size)
	_destination.position = Vector2(v.x * 0.70, v.y * 0.43) - _destination.size * 0.5 - _steer * 28.0
	_launch_stack.update_view(_photo_ship, _ascent_stage, _timer - _separated_at, _running and not _paused, _throttle, _timer)
	_mission_flag.place(v, 84.0, _eva_x, float(GameState.settings.get("camera_zoom", 1.0)))
	var descent_progress: float = 1.0 - clampf(_altitude / 160.0, 0.0, 1.0)
	var lander_x: float = ship_x if _phase == "landing" or _touchdown_display > 0.0 else 0.31 - _eva_x * 0.012
	var lander_y: float = lerpf(0.30, 0.63, descent_progress) if _phase == "landing" or _touchdown_display > 0.0 else 0.68
	_lander.position = Vector2(v.x * lander_x + _offset * 2.0, v.y * lander_y) - _lander.size * 0.5
	_lander.rotation = _steer.x * 0.12 if _phase == "landing" else 0.0
	_touchdown_dust.visible = _touchdown_display > 0.0
	_touchdown_dust.position = _lander.position + Vector2(_lander.size.x * 0.5, _lander.size.y * 0.88) - _touchdown_dust.size * 0.5
	var dust_age: float = 1.0 - _touchdown_display / 1.5
	_touchdown_dust.scale = Vector2(1.0 + dust_age * 1.8, 0.65 + dust_age * 0.44)
	_touchdown_dust.modulate.a = (1.0 - dust_age) * 0.83
	var nozzle := Vector2(0, _lander.size.y * 0.29).rotated(_lander.rotation)
	_landing_plume.position = _lander.position + _lander.pivot_offset + nozzle - Vector2(_landing_plume.size.x * 0.5, 0)
	_landing_plume.pivot_offset = Vector2(_landing_plume.size.x * 0.5, 0)
	_landing_plume.rotation = _lander.rotation
	_landing_plume.scale.y = (1.0 if _braking else 0.55) + sin(_timer * 29.0) * 0.06
	var rover_motion: float = absf(_rover_velocity) / 22.0
	var motion: float = sin(_timer * 13.0) * (rover_motion * 3.0 if _rover else absf(Flight.movement(_steer)) * 3.0)
	_avatar.position = Vector2(v.x * 0.52, v.y * 0.79 + motion) - Vector2(_avatar.size.x * 0.5, _avatar.size.y)
	_avatar.flip_h = _rover and _rover_heading < 0.0
	for i: int in range(_rocks.size()):
		var rock := _rocks[i]
		var gap: float = SAMPLES[i] - _eva_x
		rock.position = Vector2(v.x * (0.54 + gap * 0.014), v.y * 0.815) - rock.size * Vector2(0.5, 0.72)
	var antenna_offset: float = (52.0 - _eva_x) * v.x * 0.018
	_antenna.position = Vector2(v.x * 0.53 + antenna_offset, v.y * 0.76) - Vector2(_antenna.size.x * 0.5, _antenna.size.y)
	var marker_x: float = v.x * 0.5
	var marker_y: float = v.y * 0.70
	if _phase == "explore":
		marker_x = v.x * 0.5 + clampf((_eva_goal() - _eva_x) * v.x * 0.012, -v.x * 0.28, v.x * 0.28)
		marker_y = v.y * 0.44
	_marker.position = Vector2(marker_x - 150.0, marker_y)
	_marker.size = Vector2(300.0, 40)

func _refresh_photo() -> void:
	match _phase:
		"launch":
			_ascent_stage = -1
			_parallax.texture = LAUNCH_PHOTO
			_update_ascent()
			_photo_ship.texture = ROCKET_SPRITE
			_marker.visible = false
		"transfer":
			_parallax.texture = ORBIT_PHOTO if _distance < 35.0 else DEEP_SPACE
			_near_layer.texture = _parallax.texture
			_photo_ship.texture = ORBITER
			_marker.visible = false
		"landing":
			_parallax.texture = LUNAR_PHOTO
			_near_layer.texture = LUNAR_PHOTO
			_marker.visible = true
		"explore", "complete":
			_parallax.texture = LUNAR_PHOTO
			_near_layer.texture = LUNAR_PHOTO
			_photo_ship.visible = false
			_marker.visible = _phase == "explore" and _touchdown_display <= 0.0
	if _phase != "launch":
		_parallax.modulate = Color.WHITE
		_near_layer.modulate.a = 0.10
	_fit_photo()

func _update_ascent() -> void:
	var stage: int = Flight.ascent_stage(_altitude)
	if _ascent_stage == stage:
		return
	_near_layer.texture = _parallax.texture
	_near_layer.modulate = Color(1, 1, 1, 0.78 if _ascent_stage >= 0 else 0.0)
	_ascent_stage = stage
	_parallax.texture = Flight.ascent_texture(stage)
	_parallax.modulate = Color.WHITE
	if _running and stage > 0:
		if stage >= 2:
			_separated_at = _timer
		var reward_stage: String = ["launch", "cloud", "booster", "core"][stage]
		_notice_message(GameState.award_stage("moon", reward_stage))
		GameAudio.effect("stage")
		_radio.announce("ascent_%d" % stage)

func _eva_goal() -> float:
	match _eva_mission:
		"repair": return 0.0 if _comm_repaired else 52.0
		"flag": return 0.0 if _flag_planted else 84.0
	var next: int = Flight.waypoint(SAMPLES, _samples, _eva_x)
	return SAMPLES[next] if next >= 0 else 0.0

func _eva_caption(goal: float) -> String:
	if goal == 0.0:
		return "LANDER"
	if _eva_mission == "repair":
		return "REPAIR ANTENNA"
	if _eva_mission == "flag":
		return "FLAG SITE"
	return str(Catalog.discovery("moon", SAMPLES.find(goal))[0]).to_upper()

func _update_eva_art() -> void:
	_mission_flag.visible = _phase == "explore" and _flag_planted and _touchdown_display <= 0.0
	_avatar.visible = _phase == "explore" and _touchdown_display <= 0.0
	_avatar.texture = EVA_ROVER if _rover else EVA_AVATAR
	_avatar.self_modulate = Color.WHITE if _rover else Crew.eva_tint(GameState.selected_astronaut)
	for i: int in range(_rocks.size()):
		_rocks[i].visible = _avatar.visible and _eva_mission == "samples" and not _samples[i]
	_antenna.visible = _phase == "explore" and _eva_mission == "repair"
	_antenna.modulate = Color.WHITE if _comm_repaired else Color(0.8, 0.8, 0.8)

func _build_interface() -> void:
	_control_root = Control.new()
	_control_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_control_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_control_root)
	_course_display = COURSE_DISPLAY.new()
	_course_display.size = Vector2(96.0, 96.0)
	_course_display.hide()
	_control_root.add_child(_course_display)
	_pickup_display = PICKUP_DISPLAY.new()
	_control_root.add_child(_pickup_display)
	_reveal = Reveal.new()
	_control_root.add_child(_reveal)
	var metrics: PanelContainer = UI.panel()
	metrics.position = Vector2(14, 12)
	metrics.custom_minimum_size = Vector2(230, 95)
	_control_root.add_child(metrics)
	var stack: VBoxContainer = VBoxContainer.new()
	metrics.add_child(stack)
	_hud = UI.label("", 17)
	stack.add_child(_hud)
	_objective = UI.label("", 17, Color("e5efff"))
	_objective.anchor_left = 0.29
	_objective.anchor_right = 0.78
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.offset_top = 15
	_objective.offset_bottom = 75
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_control_root.add_child(_objective)
	_notice = UI.label("", 15, Color("ffe49e"))
	_notice.anchor_left = 0.33
	_notice.anchor_right = 0.73
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.offset_top = 70
	_notice.offset_bottom = 105
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_control_root.add_child(_notice)
	_flight_message = Message.new()
	_control_root.add_child(_flight_message)
	var pause: Button = UI.button("Ⅱ  PAUSE")
	pause.anchor_left = 1.0
	pause.anchor_right = 1.0
	pause.offset_left = -152
	pause.offset_right = -16
	pause.offset_top = 15
	pause.offset_bottom = 65
	pause.custom_minimum_size = Vector2.ZERO
	_control_root.add_child(pause)
	_touch_button(pause)
	_pause_toggle = pause
	pause.pressed.connect(_toggle_pause)
	# Compact camera/zoom controls are anchored to the right edge and never
	# overlap the bottom joystick or the principal flight action buttons.
	_camera_button = UI.button("CAM: CHASE")
	_camera_button.anchor_left = 1.0
	_camera_button.anchor_right = 1.0
	_camera_button.offset_left = -152
	_camera_button.offset_right = -16
	_camera_button.offset_top = 77
	_camera_button.offset_bottom = 121
	_camera_button.custom_minimum_size = Vector2.ZERO
	_camera_button.add_theme_font_size_override("font_size", 14)
	_control_root.add_child(_camera_button)
	_touch_button(_camera_button)
	_camera_button.pressed.connect(_cycle_camera)
	_zoom_in_button = UI.button("ZOOM +")
	_zoom_in_button.anchor_left = 1.0
	_zoom_in_button.anchor_right = 1.0
	_zoom_in_button.offset_left = -152
	_zoom_in_button.offset_right = -16
	_zoom_in_button.offset_top = 128
	_zoom_in_button.offset_bottom = 172
	_zoom_in_button.custom_minimum_size = Vector2.ZERO
	_control_root.add_child(_zoom_in_button)
	_touch_button(_zoom_in_button)
	_zoom_in_button.pressed.connect(func() -> void: _change_zoom(0.15))
	_zoom_out_button = UI.button("ZOOM -")
	_zoom_out_button.anchor_left = 1.0
	_zoom_out_button.anchor_right = 1.0
	_zoom_out_button.offset_left = -152
	_zoom_out_button.offset_right = -16
	_zoom_out_button.offset_top = 179
	_zoom_out_button.offset_bottom = 223
	_zoom_out_button.custom_minimum_size = Vector2.ZERO
	_control_root.add_child(_zoom_out_button)
	_touch_button(_zoom_out_button)
	_zoom_out_button.pressed.connect(func() -> void: _change_zoom(-0.15))
	var stick: Control = FLIGHT_STICK.new()
	_flight_stick = stick
	stick.anchor_top = 1.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 18
	stick.offset_right = 171
	stick.offset_top = -169
	stick.offset_bottom = -16
	_control_root.add_child(stick)
	stick.connect("axis_changed", func(v: Vector2) -> void: _steer = Vector2.ZERO if _paused else v)
	var controls: HBoxContainer = HBoxContainer.new()
	controls.anchor_left = 1.0
	controls.anchor_right = 1.0
	controls.anchor_top = 1.0
	controls.anchor_bottom = 1.0
	controls.offset_left = -620
	controls.offset_right = -18
	controls.offset_top = -85
	controls.offset_bottom = -15
	controls.add_theme_constant_override("separation", 8)
	_control_root.add_child(controls)
	_brake_button = UI.button("BRAKE")
	_brake_button.custom_minimum_size.x = 112
	controls.add_child(_brake_button)
	_touch_button(_brake_button)
	_brake_button.button_down.connect(func() -> void: _braking = true)
	_brake_button.button_up.connect(func() -> void: _braking = _native_brake_finger >= 0)
	_brake_button.mouse_exited.connect(func() -> void: _braking = _native_brake_finger >= 0)
	_secondary = UI.button("THRUST +")
	_secondary.custom_minimum_size.x = 140
	controls.add_child(_secondary)
	_touch_button(_secondary)
	_secondary.pressed.connect(_secondary_action)
	_action = UI.button("IGNITE ▶", true)
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_action)
	_touch_button(_action)
	_action.pressed.connect(_main_action)
	_pause_dialog = UI.panel()
	_pause_dialog.anchor_left = 0.27
	_pause_dialog.anchor_right = 0.73
	_pause_dialog.anchor_top = 0.18
	_pause_dialog.anchor_bottom = 0.82
	_control_root.add_child(_pause_dialog)
	_pause_dialog.visible = false
	var pause_stack: VBoxContainer = VBoxContainer.new()
	pause_stack.add_theme_constant_override("separation", 10)
	_pause_dialog.add_child(pause_stack)
	_panel_text = UI.label("", 20)
	pause_stack.add_child(_panel_text)
	_pause_actions = VBoxContainer.new()
	_pause_actions.add_theme_constant_override("separation", 6)
	pause_stack.add_child(_pause_actions)

func _touch_button(button: Button) -> void:
	# Gameplay actions respond on touch-down instead of waiting for release.
	# Keep scrollable menu buttons on their standard release behavior.
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.focus_mode = Control.FOCUS_NONE
	_touch_buttons.append(button)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_pause_dialog):
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		# Native touch owns flight buttons. Keep emulation for the scrollable pause UI.
		var emulated_target: Button = Flight.touch_target(_touch_buttons, event.position)
		if emulated_target != null and (not _paused or emulated_target == _pause_toggle):
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventScreenTouch:
		return
	var touch: InputEventScreenTouch = event
	if touch.index == _native_brake_finger and (not touch.pressed or touch.canceled):
		_native_brake_finger = -1
		_braking = false
		get_viewport().set_input_as_handled()
		return
	if not touch.pressed or touch.canceled:
		return
	var button: Button = Flight.touch_target(_touch_buttons, touch.position)
	if button == null or (_paused and button != _pause_toggle):
		return
	if button == _brake_button:
		if not _braking:
			_native_brake_finger = touch.index
			_braking = true
	else:
		button.pressed.emit()
	get_viewport().set_input_as_handled()

func _reset_flight_input() -> void:
	_native_brake_finger = -1
	_braking = false
	_steer = Vector2.ZERO
	_rover_velocity = 0.0
	if is_instance_valid(_flight_stick):
		_flight_stick.call("reset_touch")

func _flush_camera_settings() -> void:
	if is_instance_valid(_camera_save_timer) and not _camera_save_timer.is_stopped():
		_camera_save_timer.stop()
		GameState.save_local()

func _cycle_camera() -> void:
	if _paused:
		return
	var current: String = str(GameState.settings.get("camera_mode", "chase"))
	var index: int = CAMERA_MODES.find(current)
	var next: String = CAMERA_MODES[(index + 1) % CAMERA_MODES.size()]
	GameState.settings["camera_mode"] = next
	_camera_save_timer.start()
	_refresh_photo()
	_refresh_interface()
	_notice_message("Camera: %s view (photographic 2.5D)" % next.capitalize())

func _change_zoom(amount: float) -> void:
	if _paused:
		return
	GameState.settings["camera_zoom"] = clampf(float(GameState.settings.get("camera_zoom", 1.0)) + amount, 0.85, 1.7)
	_camera_save_timer.start()
	_fit_photo()
	_refresh_interface()
	_notice_message("Zoom: %d%%" % roundi(float(GameState.settings["camera_zoom"]) * 100.0))

func _physics_process(delta: float) -> void:
	if _paused:
		return
	if _phase == "complete":
		if not _transitioning:
			_next_delay -= delta
			if _next_delay <= 0.0:
				_continue_campaign()
		return
	_timer += delta
	_move_photo()
	if _phase in ["launch", "transfer"]:
		_near_layer.modulate.a = move_toward(_near_layer.modulate.a, 0.0, delta * 1.8)
	if _touchdown_display > 0.0:
		_touchdown_display = maxf(0.0, _touchdown_display - delta)
		_touchdown_dust.visible = _touchdown_display > 0.0
		_refresh_interface()
		return
	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_notice.text = ""
	# EVA walking and rover controls remain active after touchdown, even while
	# rocket engines are off. The old guard unintentionally froze exploration.
	if not _running and _phase != "explore":
		_radio.set_thrust(0.0)
		return
	match _phase:
		"launch":
			var acceleration: float = _throttle * (92.0 + 8.0 * (int(GameState.upgrades["engine"]) - 1)) + (13.0 if bool(GameState.settings.get("assisted_controls", true)) else 0.0) - 10.5
			_speed = clampf(_speed + acceleration * float(_rocket_profile["ascent"]) * delta, 0.0, 1850.0)
			var previous_altitude: float = _altitude
			_altitude = minf(MissionRange.ORBIT_ENTRY_M, _altitude + _speed * delta * 6.0)
			if previous_altitude < 100.0 and _altitude >= 100.0:
				_notice_message(GameState.award_stage("moon", "launch"))
				GameAudio.effect("success")
			_update_ascent()
			_fuel = maxf(0.0, _fuel - delta * (_throttle * 0.34 + 0.02))
			if _altitude >= MissionRange.ORBIT_ENTRY_M:
				_complete_orbit()
		"transfer":
			_update_transfer(delta)
		"landing":
			var assisted: bool = bool(GameState.settings.get("assisted_controls", true))
			var result := Flight.landing_step(_altitude, _descent, _offset, _steer.x, _braking, assisted, delta)
			_descent = result.x
			_offset = result.y
			_altitude = maxf(0.0, _altitude - _descent * delta)
			_fuel = maxf(0.0, _fuel - delta * (_throttle * 0.16 + (0.3 if _braking else 0.0)))
			if _altitude <= 0.0:
				if _gear and _descent <= 7.0 and absf(_offset) <= (18.0 if assisted else 10.0) + 2.0 * (int(GameState.upgrades["landing_gear"]) - 1):
					_finish_landing()
				else:
					_fail_landing()
		"explore":
			if _sampling > 0.0:
				_sampling = maxf(0.0, _sampling - delta)
				if _sampling <= 0.0:
					_finish_sample()
				_refresh_interface()
				return
			var axis: float = Flight.movement(_steer)
			var move_speed: float = axis * 11.0
			if _rover:
				var acceleration: float = 25.0
				if _braking:
					axis = 0.0
					acceleration = 70.0
				elif axis == 0.0:
					acceleration = 34.0
				_rover_velocity = move_toward(_rover_velocity, axis * 22.0, acceleration * delta)
				move_speed = _rover_velocity
				if absf(_rover_velocity) > 0.35:
					_rover_heading = signf(_rover_velocity)
			_eva_x = clampf(_eva_x + move_speed * delta, 0.0, 100.0)
	if _running and _fuel <= 0.0:
		_running = false
		GameAudio.effect("warning")
		_notice_message("Out of propellant. Open Pause > Supplies.")
		_save_checkpoint()
	var thrust: float = 0.0
	if _running:
		match _phase:
			"launch": thrust = _throttle
			"transfer": thrust = 0.72 if _burn_flash > 0.0 else 0.18
			"landing": thrust = 0.70 if _braking else 0.30
	_radio.set_thrust(thrust)
	_refresh_interface()
	_last_saved += delta
	if _last_saved >= 5.0:
		_last_saved = 0.0
		_save_checkpoint()

func _update_transfer(delta: float) -> void:
	var assisted: bool = bool(GameState.settings.get("assisted_controls", true))
	_burn_flash = maxf(0.0, _burn_flash - delta)
	_course_error = (_course_error + _steer * delta * 0.95).limit_length(1.0)
	if assisted and _steer.length_squared() < 0.03:
		_course_error = _course_error.move_toward(Vector2.ZERO, delta * 0.33)
	var last_distance: float = _distance
	var all_burns_complete: bool = _course_burns >= BURN_GATES.size()
	var next_gate: float = 100.0 if all_burns_complete else BURN_GATES[_course_burns]
	var desired_rate: float = lerpf(7.0, 4.0, _course_error.length()) * lerpf(0.50, 1.0, sin(PI * _distance / 100.0))
	_transfer_rate = move_toward(_transfer_rate, desired_rate, delta * 12.0)
	_distance = minf(next_gate, _distance + delta * _transfer_rate)
	if not all_burns_complete and _distance >= next_gate:
		_transfer_rate = 0.0
	_report_transfer(last_distance)
	if _fuel > 0.0:
		var reward: String = _pickup_display.call("advance", "moon", _distance, _steer.x, delta)
		if reward != "":
			GameAudio.effect("scan")
			_notice_message("Collected: " + reward)
	_fuel = maxf(0.0, _fuel - delta * (0.035 + _course_error.length() * 0.08) * float(_rocket_profile["fuel"]) / (1.0 + 0.15 * (int(GameState.upgrades["fuel"]) - 1)))
	if _distance >= 35.0 and _parallax.texture != DEEP_SPACE:
		_near_layer.texture = _parallax.texture
		_near_layer.modulate.a = 1.0
		_parallax.texture = DEEP_SPACE
	if not all_burns_complete and assisted and _distance >= next_gate and _course_error.length() <= ALIGNMENT:
		_course_correction()
	if all_burns_complete and _distance >= 100.0:
		_enter_landing()

func _report_transfer(previous: float) -> void:
	for mark: int in [25, 50, 75]:
		if previous < mark and _distance >= mark:
			_notice_message(GameState.award_stage("moon", "transfer%d" % mark) + " · " + MissionRange.route("moon", mark).replace("\n", " · "))
			_radio.announce("moon_%d" % mark)

func _course_correction() -> void:
	if not _running:
		_notice_message("Resume flight to make a course correction.")
		return
	if _course_burns >= BURN_GATES.size():
		_notice_message("Course corrections complete. Preparing for Moon descent.")
		return
	if _distance < BURN_GATES[_course_burns] - 8.0:
		_notice_message("Coast toward the next burn window.")
		return
	if _course_error.length() > ALIGNMENT:
		_notice_message("Use the joystick to move the amber cue inside the center circle.")
		return
	if _fuel < 0.7:
		_notice_message("A course correction needs propellant. Open Pause > Supplies.")
		return
	_course_burns += 1
	_course_error = Vector2.ZERO
	if _course_burns < BURN_GATES.size():
		_course_error = Vector2(0.49, -0.28) if _course_burns == 1 else Vector2(-0.43, 0.38)
	_fuel -= 0.7
	_burn_flash = 1.2
	GameAudio.effect("stage")
	if _notice_timer < 2.0:
		_notice_message("Course correction %d/%d confirmed." % [_course_burns, BURN_GATES.size()])
	_save_checkpoint()

func _complete_orbit() -> void:
	if GameState.flight_step < 3:
		for step in range(GameState.flight_step + 1, 4):
			GameState.record_flight_step(step)
	_phase = "transfer"
	_running = true
	_course_error = Vector2(-0.50, -0.32)
	_fuel = maxf(20.0, _fuel)
	_notice_message(GameState.award_stage("moon", "orbit") + " · Trans-lunar flight underway.")
	_radio.announce("earth_orbit")
	_refresh_photo()
	_save_checkpoint()

func _enter_landing() -> void:
	_phase = "landing"
	_running = true
	_gear = bool(GameState.settings.get("assisted_controls", true))
	_altitude = 160.0
	_descent = 5.8
	_throttle = 0.43
	_offset = 12.0
	_notice_message(GameState.award_stage("moon", "approach") + " · Descent underway.")
	_radio.announce("descent")
	_radio.queue_sonification("moon")
	_refresh_photo()
	_save_checkpoint()

func _finish_landing() -> void:
	_running = false
	_phase = "explore"
	_touchdown_display = 1.5
	_touchdown_grade = "A" if _descent < 4.0 else "B"
	GameState.award_landing("moon", _touchdown_grade, true)
	GameAudio.effect("success")
	_notice_message(GameState.award_stage("moon", "landing", "Superb soft landing!" if _touchdown_grade == "A" else "Excellent safe landing!"))
	_flight_message.celebrate_arrival("moon", true)
	_radio.announce("touchdown")
	_refresh_photo()
	_save_checkpoint()

func _fail_landing() -> void:
	_running = false
	_hull = maxf(30.0, _hull - 25.0 * float(_rocket_profile["hull"]))
	GameAudio.effect("impact")
	_altitude = 160.0
	_descent = 5.8
	_offset = 12.0
	_gear = bool(GameState.settings.get("assisted_controls", true))
	_notice_message("Unsafe landing. Retry free; repairs use a repair kit.")
	_save_checkpoint()

func _main_action() -> void:
	if _paused or _touchdown_display > 0.0 or _sampling > 0.0:
		return
	match _phase:
		"launch", "transfer", "landing":
			if not _running and _fuel <= 0.0:
				_notice_message("Out of propellant. Open Pause > Supplies.")
				return
			_running = not _running
			if _running:
				GameAudio.effect("launch")
				if _phase == "launch" and _altitude < 1.0:
					_flight_message.dismiss_briefing()
					_radio.announce("liftoff")
			else:
				_radio.silence()
			_notice_message("Flight active." if _running else "Flight controls paused.")
		"explore":
			_perform_eva_action()
		"complete":
			_continue_campaign()
	_refresh_interface()

func _secondary_action() -> void:
	if _paused or _touchdown_display > 0.0 or _sampling > 0.0:
		return
	match _phase:
		"launch":
			_throttle = minf(1.0, _throttle + 0.10)
		"transfer":
			_course_correction()
		"landing":
			_gear = true
			GameAudio.effect("stage")
			_notice_message("Landing gear deployed.")
		"explore":
			_rover = not _rover
			_rover_velocity = 0.0
			GameAudio.effect("stage")
			_notice_message("Rover drive engaged." if _rover else "Astronaut walking.")
		"complete":
			_to_menu()
	_refresh_interface()

func _perform_eva_action() -> void:
	# Players can select a specific task or let Mission Control suggest one.
	# Every action has a location and must be completed before returning.
	if _eva_mission == "repair":
		if not _comm_repaired and absf(_eva_x - 52.0) <= 11.0:
			if GameState.use_supply("repair_kit"):
				_comm_repaired = true
				_update_eva_art()
				GameAudio.effect("scan")
				_notice_message("Communications antenna repaired! Return to the lander.")
			else:
				_notice_message("Repair kit needed. Pause > Supplies to buy with game coins.")
		elif _comm_repaired and _eva_x <= 9.0:
			_reward_field_task("Lunar Repair Specialist", 150, 90)
		else:
			_notice_message("Drive or walk to the antenna at 52 m, then return to 0 m.")
	elif _eva_mission == "flag":
		if not _flag_planted and absf(_eva_x - 84.0) <= 11.0:
			_flag_planted = true
			GameAudio.effect("success")
			_notice_message(GameState.award_stage("moon", "flag") + " · Return safely to the lander.")
			_radio.announce("flag")
		elif _flag_planted and _eva_x <= 9.0:
			_reward_field_task("Lunar Flag Explorer", 125, 75)
		else:
			_notice_message("Travel to the flag marker at 84 m, then return to 0 m.")
	else:
		_collect_or_return()
	_refresh_interface()
	_save_checkpoint()

func _reward_field_task(badge: String, coin_reward: int, science_reward: int) -> void:
	if badge not in GameState.badges:
		GameState.badges.append(badge)
		GameState.coins += coin_reward
		GameState.science_points += science_reward
		GameState.save_local()
		GameState.progress_changed.emit()
	GameAudio.effect("success")
	_advance_lunar_task()

func _open_pause_page(page: String) -> void:
	_pause_page = page
	_update_pause_menu()

func _auto_eva_mission() -> void:
	if _count_samples() < 3:
		_select_eva_mission("samples")
	elif not _flag_planted:
		_select_eva_mission("flag")
	else:
		_select_eva_mission("repair")

func _select_eva_mission(kind: String) -> void:
	if kind not in ["samples", "repair", "flag"]:
		return
	_eva_mission = kind
	_pause_page = "main"
	if _paused:
		_toggle_pause()
	_notice_message("Selected %s mission. Use the joystick and action button." % kind)
	_refresh_interface()
	_save_checkpoint()

func _collect_or_return() -> void:
	var nearest: int = Flight.waypoint(SAMPLES, _samples, _eva_x)
	if nearest >= 0 and absf(_eva_x - SAMPLES[nearest]) <= 9.0:
		_rover_velocity = 0.0
		_sampling_index = nearest
		_sampling = 0.65
		_notice_message(str(Catalog.discovery("moon", nearest)[1]).capitalize() + "…")
	elif _count_samples() == 3 and _eva_x <= 9.0:
		if not GameState.moon_eva_sample_collected:
			GameState.collect_moon_sample()
		if GameState.complete_moon_eva():
			_advance_lunar_task()
	else:
		_notice_message("Follow the sample markers and return to the lander.")
	_refresh_interface()
	_save_checkpoint()

# Each completed field objective selects the next one without returning to menus.
func _advance_lunar_task() -> void:
	_rover_velocity = 0.0
	_reset_flight_input()
	if not GameState.moon_eva_complete:
		_eva_mission = "samples"
		_notice_message("Next task: collect lunar samples and return.")
	elif "Lunar Flag Explorer" not in GameState.badges:
		_eva_mission = "flag"
		_notice_message("Samples secured! Next task: raise the Ghana flag.")
	elif "Lunar Repair Specialist" not in GameState.badges:
		_eva_mission = "repair"
		if not _comm_repaired and int(GameState.supplies.get("repair_kit", 0)) == 0:
			GameState.supplies["repair_kit"] = 1
			GameState.save_local()
		_notice_message("Flag secured! Next task: repair the antenna.")
	else:
		_phase = "complete"
		_running = false
		_payout = GameState.record_expedition("moon", _touchdown_grade if not _touchdown_grade.is_empty() else "B", _fuel, _run_id)
		_next_destination = GameState.prepare_campaign_next()
		_next_delay = Message.COMPLETION_SECONDS
		GameAudio.effect("success")
		_flight_message.celebrate_completion("moon")
		_notice_message("Lunar campaign complete! Next: " + _next_destination.capitalize() if _next_destination != "" else "Campaign complete!")
		_clear_checkpoint()
	_refresh_interface()
	_save_checkpoint()

func _continue_campaign() -> void:
	if _transitioning:
		return
	_transitioning = true
	if _next_destination != "" and _next_destination != "moon":
		GameState.call_deferred("begin_photo_expedition", _next_destination)
	else:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/ui/expedition_log.tscn")

func _finish_sample() -> void:
	if _sampling_index < 0:
		return
	var index: int = _sampling_index
	_samples[index] = true
	_sampling_index = -1
	GameAudio.effect("scan")
	if GameState.record_discovery("moon", index):
		_attempt_discoveries += 1
		_reveal.call("show_discovery", "moon", index)
	_notice_message(GameState.award_stage("moon", "scan%d" % index) + " · %s secured (%d/3)" % [Catalog.discovery("moon", index)[0], _count_samples()])
	_save_checkpoint()

func _count_samples() -> int:
	var count: int = 0
	for has_sample in _samples:
		if has_sample:
			count += 1
	return count

func _refresh_interface() -> void:
	if _hud == null:
		return
	_launch_stack.visible = _phase == "launch"
	_photo_ship.self_modulate.a = 0.0 if _phase == "launch" else 1.0
	_launch_stack.powered = _running and not _paused and _fuel > 0.0
	_launch_stack.queue_redraw()
	_transfer_plume.visible = _phase == "transfer" and _burn_flash > 0.0 and _running and _photo_ship.visible and not _paused
	_landing_plume.visible = _phase == "landing" and _running and not _paused and _fuel > 0.0
	_update_eva_art()
	_pickup_display.visible = _phase == "transfer" and _running and not _paused
	_course_display.visible = _phase == "transfer" and not _paused and _course_burns < BURN_GATES.size()
	if _course_display.visible:
		_course_display.call("update_course", _course_error, _course_error.length() <= ALIGNMENT)
	_marker.visible = _phase == "landing" or (_phase == "explore" and _touchdown_display <= 0.0)
	match _phase:
		"launch":
			_hud.text = "%s · EARTH LAUNCH\n%s\nVEL %.0f m/s\nFUEL %d%%" % [_rocket_profile["name"], MissionRange.ascent(_altitude), _speed if _running and not _paused else 0.0, int(_fuel)]
			_objective.text = "%s · %s" % [Flight.STAGES[clampi(_ascent_stage, 0, 3)], "Steer the rocket" if _running else "Ignite to launch"]
			if _altitude <= 0.0 and not _running:
				_objective.text = ""
			_action.text = "PAUSE FLIGHT" if _running else ("IGNITE ▶" if _altitude < 1.0 else "RESUME FLIGHT ▶")
			_secondary.text = "THRUST +"
		"transfer":
			_hud.text = "MOON · SIMULATED ROUTE\n%s\nBURNS %d/%d  ·  FUEL %d%%\nCOINS %d\n%s" % [MissionRange.transfer_telemetry("moon", _distance, _transfer_rate if _running and not _paused else 0.0, not _running or _paused or _transfer_rate < 0.01), _course_burns, BURN_GATES.size(), int(_fuel), GameState.coins, GameState.flight_tally("moon", 4)]
			var window_open: bool = _course_burns < BURN_GATES.size() and _distance >= BURN_GATES[_course_burns] - 8.0
			_objective.text = "COAST TO THE MOON" if not window_open else ("BURN WINDOW · COURSE ALIGNED" if _course_error.length() <= ALIGNMENT else "BURN WINDOW · CENTER THE CUE")
			_action.text = "PAUSE FLIGHT" if _running else "RESUME TRANSFER ▶"
			_secondary.text = "CORRECT COURSE"
		"landing":
			_hud.text = "MOON LANDING\n%s\nDESCENT %.1f m/s\nFUEL %d%% · OFFSET %d m" % [MissionRange.local_range(_altitude, 160), _descent, int(_fuel), int(_offset)]
			_objective.text = "GUIDED DESCENT · Release stick to center" if bool(GameState.settings.get("assisted_controls", true)) else "MANUAL DESCENT · Steer, brake and deploy gear"
			_marker.text = "◎  LANDING ZONE"
			_action.text = "PAUSE DESCENT" if _running else "RESUME DESCENT ▶"
			_secondary.text = "GEAR ✓" if _gear else "DEPLOY GEAR"
		"explore":
			# Short lines fit the small status panel; none can wrap into vertical text.
			_hud.text = "MOON EVA: %s\nRANGE: %d m\nSAMPLES: %d/3\nFUEL: %d%%\nCOINS: %d" % [_eva_mission.to_upper(), int(_eva_x), _count_samples(), int(_fuel), GameState.coins]
			if _rover:
				_hud.text += "\nROVER: %.1f m/s" % absf(_rover_velocity)
			var goal: float = _eva_goal()
			var caption: String = _eva_caption(goal)
			var reach: float = 9.0 if _eva_mission == "samples" or goal == 0.0 else 11.0
			_marker.text = Flight.marker_text(caption, goal, _eva_x, reach)
			_objective.text = "TOUCHDOWN · GRADE %s" % _touchdown_grade if _touchdown_display > 0.0 else _marker.text
			if goal == 0.0:
				_action.text = "RETURN TO LANDER"
			else:
				match _eva_mission:
					"repair": _action.text = "REPAIR ANTENNA"
					"flag": _action.text = "PLANT FLAG"
					_: _action.text = str(Catalog.discovery("moon", SAMPLES.find(goal))[1])
			if _sampling > 0.0:
				_action.text = "SAMPLING…"
			_secondary.text = "EXIT ROVER" if _rover else "ENTER ROVER"
		"complete":
			_hud.text = "MISSION COMPLETE ✓\nGRADE %s · FUEL %d%%\n%d NEW DISCOVERIES\n%s" % [_touchdown_grade if not _touchdown_grade.is_empty() else "B", int(_fuel), _attempt_discoveries, GameState.flight_tally("moon", 4)]
			if not _payout.is_empty():
				_notice.text = _payout
			_objective.text = "NEXT: " + _next_destination.to_upper() if _next_destination != "" else "CAMPAIGN COMPLETE"
			_action.text = "CONTINUE ▶" if _next_destination != "" else "MISSION CONTROL ▶"
			_secondary.text = "MAIN MENU"
	_camera_button.text = "CAM: %s" % str(GameState.settings.get("camera_mode", "chase")).to_upper()
	_zoom_in_button.disabled = float(GameState.settings.get("camera_zoom", 1.0)) >= 1.69
	_zoom_out_button.disabled = float(GameState.settings.get("camera_zoom", 1.0)) <= 0.86
	_action.disabled = _touchdown_display > 0.0 or _sampling > 0.0
	_brake_button.visible = _phase == "landing" or (_phase == "explore" and _rover and _touchdown_display <= 0.0)
	_secondary.disabled = _touchdown_display > 0.0 or _sampling > 0.0 or (_phase == "landing" and _gear) or (_phase == "transfer" and _course_burns >= BURN_GATES.size())

func _notice_message(message: String) -> void:
	_notice.text = message
	_notice_timer = 5.0

func _toggle_pause() -> void:
	_paused = not _paused
	if _paused:
		_radio.silence()
	_reset_flight_input()
	_flush_camera_settings()
	_pause_dialog.visible = _paused
	_refresh_interface()
	if _paused:
		_pause_page = "main"
	if _paused:
		_save_checkpoint()
		_update_pause_menu()

func _update_pause_menu() -> void:
	for node in _pause_actions.get_children():
		_pause_actions.remove_child(node)
		node.queue_free()
	_panel_text.text = "GIGAORBIT · PAUSED\nCoins %d  Fuel %d%%  Hull %d%%\nFuel cells %d  Repair kits %d" % [
		GameState.coins, int(_fuel), int(_hull), int(GameState.supplies.get("fuel_cell", 0)), int(GameState.supplies.get("repair_kit", 0))]
	if _pause_page == "shop":
		_pause_button("USE FUEL CELL (+35)", _use_fuel)
		_pause_button("USE REPAIR KIT (+35)", _use_repair)
		_pause_button("BUY FUEL CELL (80 COINS)", func() -> void: _buy("fuel_cell"))
		_pause_button("BUY REPAIR KIT (100 COINS)", func() -> void: _buy("repair_kit"))
		_pause_button("BACK", func() -> void: _open_pause_page("main"))
	elif _pause_page == "missions" and _phase == "explore":
		_pause_button("AUTO CHOOSE NEXT TASK", _auto_eva_mission)
		_pause_button("COLLECT 3 LUNAR SAMPLES", func() -> void: _select_eva_mission("samples"))
		_pause_button("REPAIR COMMUNICATIONS", func() -> void: _select_eva_mission("repair"))
		_pause_button("RAISE GHANA FLAG", func() -> void: _select_eva_mission("flag"))
		_pause_button("BACK", func() -> void: _open_pause_page("main"))
	else:
		_pause_button("RESUME", _toggle_pause)
		if _phase == "explore":
			_pause_button("CHOOSE / AUTO EVA TASK", func() -> void: _open_pause_page("missions"))
		_pause_button("FUEL / REPAIR SUPPLIES", func() -> void: _open_pause_page("shop"))
		_pause_button("SAVE & MAIN MENU", _to_menu)

func _pause_button(label: String, callable: Callable) -> void:
	var b: Button = UI.button(label)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 48
	_pause_actions.add_child(b)
	b.pressed.connect(callable)

func _buy(id: String) -> void:
	if GameState.buy_supply(id):
		_notice_message("Purchased %s with virtual game coins." % id.replace("_", " "))
	else:
		_notice_message("Not enough coins or inventory is full.")
	_update_pause_menu()

func _use_fuel() -> void:
	if _fuel >= 99.9:
		_notice_message("Fuel tank is already full.")
	elif GameState.use_supply("fuel_cell"):
		_fuel = minf(100.0, _fuel + 35.0)
		_notice_message("Fuel refilled by 35%.")
		_save_checkpoint()
	else:
		_notice_message("Buy a fuel cell in the workshop.")
	_update_pause_menu()

func _use_repair() -> void:
	if _hull >= 99.9:
		_notice_message("Hull does not need repairs.")
	elif GameState.use_supply("repair_kit"):
		_hull = minf(100.0, _hull + 35.0)
		_notice_message("Hull integrity restored.")
		_save_checkpoint()
	else:
		_notice_message("Buy a repair kit.")
	_update_pause_menu()

func _save_checkpoint() -> void:
	if _phase == "complete":
		return
	var payload: Dictionary = {
		"version": 1, "phase": _phase, "running": _running, "fuel": _fuel, "rocket": _rocket_id,
		"hull": _hull, "throttle": _throttle, "altitude": _altitude,
		"speed": _speed, "distance": _distance, "descent": _descent,
		"course_burns": _course_burns, "course_error": [_course_error.x, _course_error.y],
		"offset": _offset, "eva_x": _eva_x, "samples": _samples.duplicate(),
		"gear": _gear, "rover": _rover,
		"touchdown_grade": _touchdown_grade, "new_discoveries": _attempt_discoveries, "run_id": _run_id,
		"eva_mission": _eva_mission, "flag_planted": _flag_planted, "comm_repaired": _comm_repaired,
	}
	SaveStore.write_checkpoint(CHECKPOINT_PATH, payload)
	GameState.save_local()

func _restore_checkpoint() -> void:
	if not FileAccess.file_exists(CHECKPOINT_PATH):
		return
	var file: FileAccess = FileAccess.open(CHECKPOINT_PATH, FileAccess.READ)
	if file == null:
		return
	var raw: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not raw is Dictionary or int(raw.get("version", 0)) != 1:
		return
	var restored: Dictionary = raw
	var stage: String = str(restored.get("phase", "launch"))
	if stage not in STAGES or stage == "complete":
		return
	_phase = stage
	if _phase != "launch" or float(restored.get("altitude", 0.0)) > 0.0:
		_rocket_id = str(restored.get("rocket", Fleet.STARTER))
	_running = false
	_fuel = clampf(float(restored.get("fuel", 100.0)), 0.0, 100.0)
	_hull = clampf(float(restored.get("hull", 100.0)), 30.0, 100.0)
	_throttle = clampf(float(restored.get("throttle", 0.8)), 0.0, 1.0)
	_altitude = maxf(0.0, float(restored.get("altitude", 0.0)))
	_speed = clampf(float(restored.get("speed", 0.0)), 0.0, 1850.0)
	_distance = clampf(float(restored.get("distance", 0.0)), 0.0, 100.0)
	var old_burns: int = 0
	for gate: float in BURN_GATES:
		if _distance > gate:
			old_burns += 1
	_course_burns = clampi(int(restored.get("course_burns", old_burns)), 0, BURN_GATES.size())
	var saved_course: Variant = restored.get("course_error")
	if saved_course is Array and saved_course.size() == 2:
		_course_error = Vector2(float(saved_course[0]), float(saved_course[1])).limit_length(1.0)
	_descent = clampf(float(restored.get("descent", 5.8)), 0.2, 18.0)
	_offset = clampf(float(restored.get("offset", 12.0)), -60.0, 60.0)
	_eva_x = clampf(float(restored.get("eva_x", 0.0)), 0.0, 100.0)
	_gear = bool(restored.get("gear", false)) or (_phase == "landing" and bool(GameState.settings.get("assisted_controls", true)))
	_rover = bool(restored.get("rover", false))
	_touchdown_grade = str(restored.get("touchdown_grade", ""))
	_attempt_discoveries = clampi(int(restored.get("new_discoveries", 0)), 0, 3)
	_run_id = str(restored.get("run_id", _run_id))
	_eva_mission = str(restored.get("eva_mission", "samples"))
	if _eva_mission not in ["samples", "repair", "flag"]:
		_eva_mission = "samples"
	_flag_planted = bool(restored.get("flag_planted", false))
	_comm_repaired = bool(restored.get("comm_repaired", false))
	var read_samples: Variant = restored.get("samples", [])
	if read_samples is Array and read_samples.size() == 3:
		for i in range(3):
			_samples[i] = bool(read_samples[i])

func _clear_checkpoint() -> void:
	if FileAccess.file_exists(CHECKPOINT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CHECKPOINT_PATH))

func _to_menu() -> void:
	_flush_camera_settings()
	_save_checkpoint()
	GameState.save_local()
	get_tree().change_scene_to_file(GameState.MENU)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not _paused:
			_toggle_pause()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_radio.silence()
		_reset_flight_input()
		_flush_camera_settings()
		if is_instance_valid(_flight_stick):
			_save_checkpoint()
