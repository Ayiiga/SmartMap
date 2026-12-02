extends Node

const MOON = preload("res://scenes/world/photo_mission.tscn")
const EXPEDITION = preload("res://scenes/world/photo_expedition.tscn")
const MissionRange = preload("res://scripts/flight/mission_range.gd")

const Catalog = preload("res://scripts/core/expedition_catalog.gd")
const Sonification = preload("res://scripts/flight/mission_sonification.gd")

var failures: int = 0

func _ready() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _run() -> void:
	GameState.settings["music_enabled"] = false
	GameState.settings["sound_enabled"] = false
	GameState.settings["voice_enabled"] = true
	GameAudio.sync_settings()
	GameState.current_mission = "photo_fresh_launch"
	var moon = MOON.instantiate()
	add_child(moon)
	moon.set_physics_process(false)
	moon._main_action()
	_expect(moon._launch_stack.visible and moon._launch_stack.powered, "Moon launch must show powered exhaust")
	_expect(moon._radio.playing and moon._radio.stream.resource_path.ends_with("liftoff.ogg"), "Ignition should play its bundled radio call")
	moon._altitude = 25000.0
	moon._update_ascent()
	moon._move_photo()
	_expect(moon._launch_stack.stage == 2 and moon._launch_stack.separation_age == 0.0, "Boosters must visibly separate")
	moon._altitude = 85000.0
	moon._update_ascent()
	moon._move_photo()
	_expect(moon._launch_stack.stage == 3 and moon._launch_stack.separation_age == 0.0, "Core must visibly detach while the upper stage continues")
	moon._complete_orbit()
	moon._refresh_interface()
	_expect(not moon._launch_stack.visible and "384,400 km" in moon._hud.text, "Orbit insertion should display the route distance")
	moon._distance = 25.0
	moon._report_transfer(24.9)
	_expect(moon._radio.stream.resource_path.ends_with("moon_25.ogg") and "96,100 km" in moon._notice.text, "Quarter-way report should speak and show route distances")
	moon._phase = "explore"
	moon._eva_mission = "flag"
	moon._eva_x = 84.0
	moon._perform_eva_action()
	moon._move_photo()
	_expect(moon._mission_flag.visible and moon._eva_goal() == 0.0, "Planting must show the Ghana flag and send player back")
	var flag_x: float = moon._mission_flag.position.x
	moon._eva_x -= 8.0
	moon._move_photo()
	_expect(moon._mission_flag.position.x > flag_x, "Flag must be fixed to the terrain as the player walks away")
	moon._save_checkpoint()
	moon._radio.stop()
	moon.queue_free()
	await get_tree().process_frame
	GameState.current_mission = "photo_earth_moon"
	moon = MOON.instantiate()
	add_child(moon)
	_expect(moon._mission_flag.visible, "Loading the checkpoint must restore the planted flag")
	moon._radio.stop()
	moon.queue_free()
	await get_tree().process_frame

	GameState.completed_planets["mars"] = true
	GameState.destination_planet = "jupiter"
	var orbit = EXPEDITION.instantiate()
	add_child(orbit)
	orbit.set_process(false)
	orbit._main_action()
	_expect(orbit._launch_stack.visible and orbit._launch_stack.powered, "Expedition launch must show the exhaust")
	orbit._phase = "approach"
	orbit._running = true
	orbit._progress = 20.0
	orbit._process(0.1)
	_expect(orbit._transfer_rate > 0.0 and orbit._progress > 20.0 and "VEL" in orbit._telemetry.text and "ETA" in orbit._telemetry.text, "Transfer must accelerate and publish live telemetry")
	orbit._main_action()
	_expect("VEL 0.0" in orbit._telemetry.text and "ETA HOLD" in orbit._telemetry.text, "Paused transfer must show a held ETA")
	orbit._phase = "explore"
	orbit._update_backdrop()
	_expect(orbit._planet_view.visible and orbit._planet_view.texture.resource_path.ends_with("nasa-jupiter-juno-closeup.jpg"), "Jupiter flyby should frame the bundled Juno spacecraft image")
	orbit._running = false
	orbit._position = 29.5
	orbit._axis = Vector2(0, -1)
	var wallet: int = GameState.coins
	orbit._process(0.1)
	_expect(GameState.coins == wallet and orbit._orbit_velocity > 0.0, "Orbit craft should accelerate before crossing the beacon")
	for tick in range(3):
		orbit._process(0.1)
	_expect(GameState.coins == wallet + 25, "Forward orbit movement must collect a coin beacon without sideways input")
	_expect("COINS %d" % (wallet + 25) in orbit._telemetry.text and "FLOWN" in orbit._telemetry.text, "Coin and flyby distances must update immediately")
	orbit._process(0.1)
	_expect(GameState.coins == wallet + 25, "The same beacon may not award twice")
	_expect(orbit._orbit_traveled > 0.0 and orbit._pickup_display.visible, "Flyby distance and pickup guide must stay active")
	orbit._position = 74.0
	orbit._orbit_velocity = 0.0
	orbit._axis = Vector2(0, 1)
	var science: int = GameState.science_points
	for tick in range(4):
		orbit._process(0.1)
	_expect(GameState.science_points == science + 20 and orbit._orbit_velocity < 0.0, "Reverse orbit movement must log the science beacon")
	_expect(MissionRange.route("neptune", 75.0) == "COVERED 3,259,050,000 km\nLEFT 1,086,350,000 km", "Large distances must preserve accuracy and grouping")
	orbit._radio.stop()
	orbit.queue_free()
	await get_tree().process_frame

	GameState.completed_planets["moon"] = true
	GameState.upgrades["engine"] = 2
	GameState.upgrades["landing_gear"] = 2
	GameState.destination_planet = "mars"
	var mars = EXPEDITION.instantiate()
	add_child(mars)
	mars.set_process(false)
	mars._phase = "explore"
	mars._checks.assign([true, true, true])
	mars._position = 90.0
	mars._interact()
	mars._refresh()
	_expect(mars._mission_flag.visible and mars._goal() == 0.0, "Mars surface should show the permanent flag before the return leg")
	mars._radio.stop()
	mars.queue_free()
	await get_tree().create_timer(0.25).timeout
	GameState.destination_planet = "mars"
	mars = EXPEDITION.instantiate()
	add_child(mars)
	mars.set_process(false)
	_expect(mars._mission_flag.visible, "Mars checkpoint must restore the flag")
	mars.queue_free()
	await get_tree().process_frame

	var previous_xp: int = GameState.expedition_xp()
	var previous_coins: int = GameState.coins
	var payout: String = GameState.record_expedition("mercury", "B", 80.0, "first")
	_expect("SILVER MEDAL" in payout and GameState.coins > previous_coins and GameState.expedition_xp() > previous_xp, "A first clear must award coins, XP and a medal")
	previous_coins = GameState.coins
	previous_xp = GameState.expedition_xp()
	_expect(GameState.record_expedition("mercury", "B", 80.0, "first").is_empty(), "A repeated completion must be idempotent")
	GameState.record_expedition("mercury", "A", 92.0, "replay")
	GameState.load_local()
	_expect(GameState.coins == previous_coins and GameState.expedition_xp() == previous_xp and int(GameState.expedition_records["mercury"]["medal"]) == 3, "Replay may improve the medal without duplicating the offline payout")

	for body: String in ["mercury", "venus", "uranus", "pluto", "arrokoth"]:
		_expect(body in Catalog.DESTINATIONS and Catalog.RECORDS[body].size() == 3 and MissionRange.ROUTE_KM.has(body) and MissionRange.FLYBY_KM.has(body), "Route and survey data must agree for " + body)
		_expect(Catalog.texture(body, 2).resource_path.ends_with("nasa-%s.webp" % body) and Catalog.rarity(2) == "RARE", "Rare survey must reveal the selected body's image")
		_expect(Sonification.for_body(body) != null, "Body must have an offline sonification")
		for mark: int in [25, 50, 75]:
			_expect(ResourceLoader.exists("res://assets/audio/mission_radio/%s_%d.ogg" % [body, mark]), "All transfer calls must be bundled")
	_expect(not GameState.planet_unlocked("arrokoth"), "Arrokoth must start locked")
	GameState.badges.append("Photo Explorer: Pluto")
	GameState.badges.append("Photo Explorer: Kuiper Belt")
	_expect(GameState.planet_unlocked("arrokoth"), "Arrokoth must unlock after Pluto and the Kuiper Belt")
	print("Flight feedback smoke: %d failed checks" % failures)
	get_tree().quit(1 if failures else 0)
