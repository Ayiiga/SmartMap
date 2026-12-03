extends Node
## Real scene startup smoke test. Run as a main-scene override so autoloads exist.
## This is not a physical Android touchscreen or rendering quality test.
const Fleet = preload("res://scripts/rocket/fleet_catalog.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")
const Catalog = preload("res://scripts/core/expedition_catalog.gd")
const MissionRange = preload("res://scripts/flight/mission_range.gd")

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	for body: String in Catalog.FLYBY_PREREQUISITES:
		if GameState.planet_unlocked(body):
			failures.append("Flyby started unlocked: " + body)
	GameState.coins = 2000
	GameState.flight_complete = true
	GameState.flight_rewards_claimed = true
	GameState.crew_confirmed = true
	GameState.completed_planets["moon"] = true
	GameState.upgrades["engine"] = 2
	GameState.upgrades["landing_gear"] = 2
	GameState.moon_eva_sample_collected = false
	GameState.moon_eva_complete = false
	await _check_compact_menu()
	for name: String in ["main_menu", "crew_screen", "missions_screen", "workshop_screen", "rewards_screen", "settings_screen", "expedition_log"]:
		await _probe("res://scenes/ui/%s.tscn" % name, name)
	await _probe("res://scenes/world/launch_world.tscn", "launch_world")
	GameState.destination_planet = "moon"
	await _probe("res://scenes/world/planet_transfer.tscn", "planet_transfer")
	await _probe("res://scenes/world/planet_landing.tscn", "planet_landing")
	await _probe("res://scenes/world/moon_eva.tscn", "moon_eva")
	GameState.destination_planet = "mars"
	await _probe("res://scenes/world/planet_transfer.tscn", "planet_transfer")
	await _probe("res://scenes/world/planet_landing.tscn", "planet_landing")
	GameState.moon_eva_complete = false
	GameState.flight_pickups.clear()
	await _probe("res://scenes/world/photo_mission.tscn", "photo_mission")
	GameState.destination_planet = "mars"
	await _probe("res://scenes/world/photo_expedition.tscn", "mars_photo")
	GameState.completed_planets["mars"] = true
	for body: String in Catalog.DESTINATIONS.slice(1):
		GameState.destination_planet = body
		await _probe("res://scenes/world/photo_expedition.tscn", body + "_photo")
	GameState.load_local()
	if GameState.discoveries.size() != Catalog.RECORDS.size() * 3 or int(GameState.expedition_records.get("ceres", {}).get("flights", 0)) != 1:
		failures.append("Offline discoveries and expedition records did not survive reload")
	if GameState.current_mission != "expedition_log":
		failures.append("The completed outer-system campaign did not save its replay destination")
	await _probe("res://scenes/ui/expedition_log.tscn", "expedition_log")
	for failure: String in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: Main menu, crew, touch controls, all %d photo expeditions, route briefings, celebrations and offline discovery records" % Catalog.RECORDS.size())
		get_tree().quit(0)
	else:
		get_tree().quit(1)

func _probe(path: String, screen: String) -> void:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		failures.append("Missing playable scene: " + path)
		return
	if screen == "photo_mission":
		const SaveStore = preload("res://scripts/core/save_store.gd")
		SaveStore.write_checkpoint("user://gigaorbit_photo_checkpoint_v1.json", {"version": 1, "phase": "landing"})
		GameState.current_mission = "photo_fresh_launch"
	var node: Node = packed.instantiate()
	get_tree().root.add_child(node)
	await get_tree().process_frame
	if not is_instance_valid(node):
		failures.append("Scene disappeared unexpectedly: " + path)
		return
	if path.begins_with("res://scenes/ui/"):
		_check_menu_frame(node, screen)
	match screen:
		"main_menu":
			_expect_button(node, "LAUNCH FROM EARTH", screen)
			_expect_button(node, "Select astronauts", screen)
			_expect_button(node, "Select rocket", screen)
			_expect_button(node, "Open settings", screen)
			_expect_button(node, "MISSIONS & PLANETS", screen)
			_expect_button(node, "Classic Rocket Pilot", screen)
		"missions_screen":
			_expect_button(node, "FLY TO THE MOON", screen)
			_expect_button(node, "FLY TO MARS", screen)
		"expedition_log":
			var basalt: Label
			for item: Node in node.find_children("*", "Label", true, false):
				var label := item as Label
				if label.text.begins_with("Lunar basalt · "):
					basalt = label
					break
			if basalt == null or basalt.size.x < (basalt.get_parent() as Control).size.x * 0.7:
				failures.append("Expedition Log specimen text does not fill its row")
		"crew_screen":
			_expect_button(node, "Save crew", screen)
			var starter: Button = node.get("_cards")["Flight Cadets:nambe"]
			if not starter.disabled or "Selected" not in starter.text:
				failures.append("The selected starter astronaut lacks a visible selected state")
			_check_paid_crew(node)
		"workshop_screen":
			_expect_button(node, "SAVE ROCKET DESIGN", screen)
			_check_shop(node)
		"settings_screen":
			_expect_button(node, "TEST ROCKET SOUND", screen)
		"rewards_screen":
			_expect_button(node, "UPGRADE ROCKET", screen)
		"planet_transfer":
			_expect_button(node, "BEGIN GUIDED TRANSFER", screen)
		"launch_world":
			if node.find_child("FlightStick", true, false) == null:
				failures.append("GigaOrbit rocket steering joystick missing")
			var rocket := node.get("_rocket") as RocketVehicle
			if rocket.rocket_id != "swift" or rocket.snapshot().get("rocket") != "swift":
				failures.append("Equipped fleet model did not load in classic flight")
			rocket.phase = RocketVehicle.Phase.SEPARATION
			if not rocket.separate_stage() or not is_instance_valid(node.get("_debris")):
				failures.append("Classic staging did not leave behind the modelled first stage")
		"moon_eva":
			_expect_button(node, "PAUSE / SAVE", screen)
			var astronaut: Node3D = node.get("_player") as Node3D
			if astronaut == null:
				failures.append("Moon EVA astronaut missing")
			else:
				var drive := _find_button(node, "DRIVE ROVER")
				if drive == null:
					failures.append("Classic lunar EVA is missing a rover button")
				else:
					drive.pressed.emit()
					if not bool(astronaut.get("driving_rover")) or not (node.get("_rover") as Node3D).visible:
						failures.append("Classic rover did not enter driving mode")
					astronaut.move_stick = Vector2(1.0, 0.0)
					astronaut.call("_physics_process", 0.1)
					if Vector2(astronaut.velocity.x, astronaut.velocity.z).length() <= 0.0:
						failures.append("Classic rover did not respond to steering")
					astronaut.move_stick = Vector2.ZERO
				astronaut.position = Vector3(12.0, 1.0, -11.0)
				node.call("_interact")
				if not GameState.moon_eva_sample_collected:
					failures.append("Moon EVA sample collection failed")
				astronaut.position = Vector3(0.0, 1.0, 12.0)
				node.call("_interact")
				if not GameState.moon_eva_complete:
					failures.append("Moon EVA sample return did not award completion")
		"planet_landing":
			_expect_button(node, "BRAKE", screen)
			_expect_button(node, "FUEL +35", screen)
			if node.find_child("FlightStick", true, false) == null:
				failures.append("Landing steering joystick missing")
			var legs: Button = _find_button(node, "GEAR")
			if legs == null:
				failures.append("Landing gear button missing")
			else:
				legs.pressed.emit()
				var sim: Object = node.get("_sim") as Object
				if sim == null or not bool(sim.get("legs")):
					failures.append("Landing legs button did not deploy gear")
			var throttle: Button = _find_button(node, "BRAKE")
			if throttle != null:
				var sim2: Object = node.get("_sim") as Object
				var before: float = float(sim2.get("throttle"))
				throttle.pressed.emit()
				if float(sim2.get("throttle")) <= before:
					failures.append("Brake/thrust button failed to increase engine throttle")
	if screen == "photo_mission" or screen.ends_with("_photo"):
		await _flight_and_surface(node, screen)
	get_tree().paused = false
	node.queue_free()
	await get_tree().process_frame

func _check_compact_menu() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(910, 440)
	add_child(viewport)
	for name: String in ["main_menu", "crew_screen", "workshop_screen", "settings_screen", "rewards_screen"]:
		var menu: Control = load("res://scenes/ui/%s.tscn" % name).instantiate()
		viewport.add_child(menu)
		# Give nested containers time to adjust to the narrower viewport.
		await get_tree().process_frame
		await get_tree().process_frame
		_check_menu_frame(menu, name)
		var scroll: ScrollContainer = menu.find_child("MenuScroll", true, false)
		var body: Control = menu.find_child("MenuContent", true, false)
		var back: Button = menu.find_child("MenuBack", true, false)
		if scroll != null and body != null and back != null:
			var header_position: Vector2 = back.get_global_rect().position
			var wheel := InputEventMouseButton.new()
			wheel.position = scroll.get_global_rect().get_center()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			viewport.push_input(wheel, true)
			await get_tree().process_frame
			if scroll.scroll_vertical <= 0 or back.get_global_rect().position != header_position:
				failures.append("%s must scroll without moving its compact header" % name)
			if body.size.x > scroll.size.x + 1.0:
				failures.append("%s content overflows its compact viewport horizontally" % name)
		menu.queue_free()
		await get_tree().process_frame
	viewport.queue_free()
	await get_tree().process_frame

func _check_menu_frame(node: Node, screen: String) -> void:
	var scroll: ScrollContainer = node.find_child("MenuScroll", true, false)
	var back: Button = node.find_child("MenuBack", true, false)
	if scroll == null or back == null or scroll.is_ancestor_of(back) or back.pressed.get_connections().is_empty():
		failures.append("%s is missing a fixed, connected navigation button or a scrollable body" % screen)
		return
	if scroll.size.y < 120.0:
		failures.append("%s header or footer obscures the scroll area" % screen)
	if screen != "main_menu" and "Back" not in back.text:
		failures.append("%s is missing a Back button" % screen)

func _flight_and_surface(scene: Node, screen: String) -> void:
	var moon: bool = screen == "photo_mission"
	var surface: bool = moon or screen.trim_suffix("_photo") in Catalog.SURFACE_DESTINATIONS
	var tick: String = "_physics_process" if moon else "_process"
	var axis_key: String = "_steer" if moon else "_axis"
	var range_key: String = "_eva_x" if moon else "_position"
	scene.set_process(false)
	scene.set_physics_process(false)
	await get_tree().process_frame
	var action := scene.get("_action") as Button
	if scene.get("_phase") != "launch" or "IGNITE" not in action.text:
		failures.append("%s did not start at the Earth launchpad" % screen)
		return
	var stack: Node2D = scene.get("_launch_stack")
	if stack.get("rocket_id") != "swift":
		failures.append("Equipped fleet model did not load in photographic flight")
	var message: Control = scene.get("_flight_message")
	var headline: Label = message.get("_headline")
	var detail: Label = message.get("_detail")
	var target: String = "moon" if moon else screen.trim_suffix("_photo")
	var name_upper: String = Catalog.title(target).to_upper()
	var km: String = MissionRange.grouped(MissionRange.ROUTE_KM[target])
	if not message.visible or headline.text != "EARTH TO " + name_upper or km + " km to cover" not in detail.text:
		failures.append("%s did not brief the route and expected distance before ignition" % screen)
	_touch(0, action.get_global_rect().get_center(), true)
	var emulated := InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.position = action.get_global_rect().get_center()
	get_viewport().push_input(emulated, true)
	_touch(0, action.get_global_rect().get_center(), false)
	if not bool(scene.get("_running")) or message.visible:
		failures.append("%s first touch did not ignite once" % screen)
		return
	var stages: Dictionary = {}
	for frame in range(3000):
		stages[scene.get("_ascent_stage")] = true
		if scene.get("_phase") != "launch":
			break
		scene.call(tick, 1.0 / 60.0)
	if stages.size() != 4 or not bool(scene.get("_running")):
		failures.append("%s skipped ascent scenes or stopped at orbit" % screen)
		return
	if moon:
		var pickup: Control = scene.get("_pickup_display")
		var before: int = GameState.coins
		if pickup.call("advance", "moon", 14.0, 0.65, 1.0) != "":
			failures.append("Pickup accepted the wrong steering lane")
		if pickup.call("advance", "moon", 14.0, -0.65, 1.0) != "+25 COINS" or GameState.coins != before + 25:
			failures.append("Aligned coin beacon did not credit wallet")
		GameState.load_local()
		if pickup.call("advance", "moon", 14.0, -0.65, 1.0) != "" or GameState.coins != before + 25:
			failures.append("Coin beacon duplicated after save reload")
		_check_manual_transfer(scene, tick)
	for frame in range(3600):
		if scene.get("_phase") not in ["transfer", "approach"]:
			break
		scene.call(tick, 1.0 / 60.0)
	if moon and int(scene.get("_course_burns")) != 3:
		failures.append("Moon transfer did not complete all course corrections")
	if surface:
		await get_tree().process_frame
		var stick := scene.get("_flight_stick") as Control
		var brake := scene.get("_brake_button" if moon else "_brake") as Button
		var stick_point: Vector2 = stick.get_global_rect().get_center() + Vector2(-45, 0)
		_touch(1, stick_point, true)
		_touch(0, brake.get_global_rect().get_center(), true)
		if not bool(scene.get("_braking")) or float((scene.get(axis_key) as Vector2).x) >= -0.4:
			failures.append("%s could not steer and brake together with reversed finger order" % screen)
		_touch(0, brake.get_global_rect().get_center(), false)
		if bool(scene.get("_braking")) or float((scene.get(axis_key) as Vector2).x) >= -0.4:
			failures.append("%s releasing brake interrupted steering" % screen)
		_touch(1, stick_point, false)
		for frame in range(4400):
			if scene.get("_phase") == "explore" and float(scene.get("_touchdown_display")) <= 0.0:
				break
			scene.call(tick, 1.0 / 60.0)
	if scene.get("_phase") != "explore":
		failures.append("%s did not reach its surface or orbit objective" % screen)
		return
	if not message.visible or "CONGRATULATIONS!" not in headline.text or Catalog.title(target) not in detail.text:
		failures.append("%s did not celebrate arrival" % screen)
	if screen == "jupiter_photo":
		scene.set("_position", 35.0)
		scene.set(axis_key, Vector2(0.65, 0.0))
		var previous_wallet: int = GameState.coins
		scene.call(tick, 0.25)
		if GameState.coins != previous_wallet + 25 or not GameState.pickup_logged("jupiter", 4):
			failures.append("Orbital coin beacon did not update the flight tally")
		scene.set(axis_key, Vector2.ZERO)
	var rover := scene.get("_secondary") as Button
	if surface:
		rover.pressed.emit()
		var vehicle := scene.get("_avatar" if moon else "_vehicle") as TextureRect
		if not vehicle.visible or not vehicle.texture.resource_path.ends_with("moon-rover.webp" if moon else "eva-rover.webp"):
			failures.append("%s rover mode did not show its vehicle" % screen)
	elif rover.visible:
		failures.append("%s flyby displayed a rover control" % screen)
	if moon:
		await get_tree().process_frame
		scene.set("_steer", Vector2.RIGHT)
		for frame in range(24):
			scene.call(tick, 1.0 / 60.0)
		var speed_before: float = float(scene.get("_rover_velocity"))
		var rover_brake := scene.get("_brake_button") as Button
		_touch(0, rover_brake.get_global_rect().get_center(), true)
		for frame in range(24):
			scene.call(tick, 1.0 / 60.0)
		_touch(0, rover_brake.get_global_rect().get_center(), false)
		scene.set("_steer", Vector2.ZERO)
		if speed_before < 5.0 or absf(float(scene.get("_rover_velocity"))) > 0.1:
			failures.append("Moon rover did not stop when braking with the joystick held")
	var goals: Array[float] = [20.0, 51.0, 82.0]
	if moon:
		goals = [22.0, 48.0, 76.0]
	if screen == "mars_photo":
		goals.append(90.0)
	goals.append(0.0)
	for goal: float in goals:
		var direction: float = signf(goal - float(scene.get(range_key)))
		scene.set(axis_key, Vector2(direction, -direction))
		for frame in range(660):
			scene.call(tick, 1.0 / 60.0)
			if absf(goal - float(scene.get(range_key))) < 5.0:
				break
		scene.set(axis_key, Vector2.ZERO)
		if not surface:
			for frame in range(30):
				scene.call(tick, 1.0 / 60.0)
		var marker := scene.get("_marker") as Label
		if "IN REACH" not in marker.text:
			failures.append("%s waypoint %d was unreachable" % [screen, goal])
			return
		action.pressed.emit()
		if not moon and goal in [20.0, 51.0, 82.0]:
			for frame in range(76):
				scene.call(tick, 1.0 / 60.0)
		if moon and goal > 0.0:
			for frame in range(44):
				scene.call(tick, 1.0 / 60.0)
			var rock := scene.get("_rocks")[[22.0, 48.0, 76.0].find(goal)] as TextureRect
			if rock.visible:
				failures.append("Collected Moon sample remained visible")
	if moon:
		if scene.get("_eva_mission") != "flag":
			failures.append("Lunar sample return did not automatically select flag task")
		scene.set("_eva_x", 84.0)
		action.pressed.emit()
		scene.set("_eva_x", 0.0)
		action.pressed.emit()
		if scene.get("_eva_mission") != "repair":
			failures.append("Flag return did not automatically select repair task")
		scene.set("_eva_x", 52.0)
		action.pressed.emit()
		scene.set("_eva_x", 0.0)
		action.pressed.emit()
		if scene.get("_next_destination") != "mars" or GameState.destination_planet != "mars":
			failures.append("Lunar completion did not schedule Mars")
	elif screen == "mars_photo" and scene.get("_next_destination") != "mercury":
		failures.append("Mars completion did not schedule Mercury")
	if scene.get("_phase") != "complete":
		failures.append("%s could not complete its mission and return" % screen)
	elif not message.visible or "CONGRATULATIONS!" not in headline.text or "mission complete" not in detail.text:
		failures.append("%s did not celebrate completion" % screen)

func _check_paid_crew(crew_screen: Node) -> void:
	var buttons: Dictionary = crew_screen.get("_cards")
	var crew_button: Button = buttons["Flight Cadets:ama"]
	var wallet: int = GameState.coins
	if "450 COINS" not in crew_button.text or GameState.assign_crew("Flight Cadets", "ama"):
		failures.append("Paid cadet could be assigned before recruitment or the price was hidden")
	crew_button.pressed.emit()
	if GameState.coins != wallet - Crew.price("ama") or not GameState.owns_crew("ama"):
		failures.append("Recruitment did not debit the correct amount")
	crew_button.pressed.emit()
	GameState.load_local()
	if GameState.crew_slots["Flight Cadets"] != "ama" or GameState.selected_astronaut != "ama":
		failures.append("Premium astronaut selection did not persist offline")
	if GameState.recruit_crew("ama") or GameState.coins != wallet - Crew.price("ama"):
		failures.append("Duplicate crew recruitment charged coins")

func _check_shop(workshop: Node) -> void:
	var wallet: int = GameState.coins
	var fleet_buttons: Dictionary = workshop.get("_fleet_buttons")
	var supplies: Dictionary = workshop.get("_supply_buttons")
	var rocket: Button = fleet_buttons["swift"]
	var fuel: Button = supplies["fuel_cell"]
	var repair: Button = supplies["repair_kit"]
	if "650 COINS" not in rocket.text or "80 COINS" not in fuel.text or "100 COINS" not in repair.text:
		failures.append("Coin prices are missing in the workshop")
	if GameState.equip_rocket("swift") or GameState.buy_rocket("horizon"):
		failures.append("Locked rocket equipped or insufficient funds accepted")
	fuel.pressed.emit()
	repair.pressed.emit()
	rocket.pressed.emit()
	rocket.pressed.emit()
	GameState.load_local()
	if GameState.active_rocket != "swift" or not GameState.owns_rocket("swift"):
		failures.append("Purchased rocket ownership and loadout did not persist")
	if GameState.coins != wallet - 80 - 100 - int(Fleet.entry("swift")["price"]):
		failures.append("Workshop purchases did not charge the listed prices")
	if int(GameState.supplies["fuel_cell"]) != 1 or int(GameState.supplies["repair_kit"]) != 1:
		failures.append("Workshop purchases did not add items to the inventory")
	if GameState.buy_rocket("swift"):
		failures.append("A rocket could be purchased twice")

func _check_manual_transfer(scene: Node, tick: String) -> void:
	GameState.settings["assisted_controls"] = false
	var burn := scene.get("_secondary") as Button
	for frame in range(720):
		scene.call(tick, 1.0 / 60.0)
	if int(scene.get("_course_burns")) != 0 or not is_equal_approx(float(scene.get("_distance")), 26.0):
		failures.append("Manual transfer did not wait at its burn window")
	burn.pressed.emit()
	if int(scene.get("_course_burns")) != 0:
		failures.append("Manual transfer accepted a misaligned correction")
	for frame in range(80):
		var error: Vector2 = scene.get("_course_error")
		if error.length() <= 0.12:
			break
		scene.set("_steer", -error.normalized())
		scene.call(tick, 1.0 / 60.0)
	scene.set("_steer", Vector2.ZERO)
	burn.pressed.emit()
	if int(scene.get("_course_burns")) != 1:
		failures.append("Manual transfer ignored an aligned course correction")
	GameState.settings["assisted_controls"] = true

func _touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	get_viewport().push_input(event, true)

func _expect_button(root: Node, phrase: String, where: String, report: bool = true) -> void:
	if _find_button(root, phrase) == null and report:
		failures.append("%s button missing from %s" % [phrase, where])

func _find_button(root: Node, phrase: String) -> Button:
	if root is Button and phrase.to_upper() in (root as Button).text.to_upper():
		return root as Button
	for child: Node in root.get_children():
		var found: Button = _find_button(child, phrase)
		if found != null:
			return found
	return null
