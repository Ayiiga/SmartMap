extends Node
## Single owner for local profile, unlocks and settings. No network calls.
signal progress_changed
signal settings_changed

const SaveStore = preload("res://scripts/core/save_store.gd")
const Expedition = preload("res://scripts/core/expedition_catalog.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")
const Fleet = preload("res://scripts/rocket/fleet_catalog.gd")
const MENU: String = "res://scenes/ui/main_menu.tscn"
const TRAINING: String = "res://scenes/world/training_world.tscn"
const FLIGHT: String = "res://scenes/world/launch_world.tscn"
const TRANSFER: String = "res://scenes/world/planet_transfer.tscn"
const LANDING: String = "res://scenes/world/planet_landing.tscn"
const MOON_EVA: String = "res://scenes/world/moon_eva.tscn"
const COMETS: String = "res://scenes/world/comet_field.tscn"
const PHOTO_MISSION: String = "res://scenes/world/photo_mission.tscn"
const PHOTO_EXPEDITION: String = "res://scenes/world/photo_expedition.tscn"
const DEFAULT_SETTINGS: Dictionary = {
	"graphics": 0,
	"target_fps": 30,
	"volume": 0.70,
	"music_enabled": true,
	"music_volume": 0.35,
	"sound_enabled": true,
	"sound_volume": 0.65,
	"voice_enabled": true,
	"camera_inverted": false,
	"camera_mode": "chase",
	"camera_zoom": 1.0,
	"voice_volume": 0.8,
	"assisted_controls": true,
	"debug_overlay": false
}

## Three permanent crew roles and one pilot-controlled lander.
var crew_slots: Dictionary = {"Flight Cadets": "nambe", "Rocket Pilots": "ayiiga", "Science Explorers": "zuuri"}
var crew_confirmed: bool = false
var coins: int = 250
var owned_rockets: Dictionary = {}
var owned_crew: Dictionary = {}
var active_rocket: String = Fleet.STARTER
# Bounded, profile-scoped flight collectibles; IDs survive checkpoint rewinds.
var flight_pickups: Dictionary = {}
var attempted_pickups: Dictionary = {}
var discoveries: Dictionary = {}
var expedition_records: Dictionary = {}
var completed_planets: Dictionary = {"moon": false, "mars": false}
var landing_grades: Dictionary = {}
var landing_attempts: Dictionary = {"moon": 0, "mars": 0}
var badges: Array[String] = []
var upgrades: Dictionary = {"engine": 1, "fuel": 1, "landing_gear": 1}
# Consumables are offline inventory, kept separate from permanent rocket upgrades.
var supplies: Dictionary = {"fuel_cell": 0, "repair_kit": 0}
var destination_planet: String = "moon"
var landing_checkpoint: Dictionary = {}
var checkpoint_revive: bool = false
var moon_eva_complete: bool = false
var moon_eva_sample_collected: bool = false
var moon_eva_position: Array = [0.0, 1.5, 4.0]
var comet_best: int = 0
var comet_completed: bool = false
var comet_clear_count: int = 0
var profile_name: String = "Explorer"
var selected_astronaut: String = "nambe"
var flight_step: int = 0
var flight_complete: bool = false
var flight_rewards_claimed: bool = false
var flight_checkpoint: Dictionary = {}
var current_mission: String = "training_001"
var objective_index: int = 0
var training_complete: bool = false
var science_points: int = 0
var checkpoint_position: Array = [0.0, 1.5, 10.0]
var mission_rewards_claimed: bool = false
var rocket_design: Dictionary = {"fuel_tanks": 1, "boosters": 0}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var active_session: bool = false
var has_started: bool = false

func _ready() -> void:
	load_local()
	apply_settings()

func planet_unlocked(planet: String) -> bool:
	if planet == "moon":
		return flight_complete or flight_rewards_claimed
	if planet == "mars":
		return bool(completed_planets.get("moon", false)) and int(upgrades.get("engine", 1)) >= 2 and int(upgrades.get("landing_gear", 1)) >= 2
	if planet in ["mercury", "venus", "europa", "jupiter", "saturn", "titan"]:
		return bool(completed_planets.get("mars", false))
	if planet in ["uranus", "neptune"]:
		return bool(completed_planets.get("saturn", false))
	if planet in ["ceres", "pluto", "kuiper"]:
		return "Photo Explorer: Neptune" in badges
	if planet == "arrokoth":
		return "Photo Explorer: Kuiper Belt" in badges and "Photo Explorer: Pluto" in badges
	if Expedition.FLYBY_PREREQUISITES.has(planet):
		var prior: String = Expedition.FLYBY_PREREQUISITES[planet]
		return ("Photo Explorer: " + Expedition.title(prior)) in badges
	return false

func can_upgrade(part: String) -> bool:
	return upgrades.has(part) and int(upgrades[part]) < 3 and coins >= upgrade_price(part)

func upgrade_price(part: String) -> int:
	var base: Dictionary = {"engine": 500, "fuel": 260, "landing_gear": 350}
	return int(base.get(part, 100000)) * int(upgrades.get(part, 1))

func buy_upgrade(part: String) -> bool:
	if not can_upgrade(part):
		return false
	coins -= upgrade_price(part)
	upgrades[part] = int(upgrades[part]) + 1
	save_local()
	progress_changed.emit()
	return true

func supply_price(item: String) -> int:
	return int({"fuel_cell": 80, "repair_kit": 100}.get(item, 100000))

func owns_rocket(id: String) -> bool:
	return id == Fleet.STARTER or owned_rockets.has(id)

func owns_crew(crew_id: String) -> bool:
	return crew_id in Crew.IDS or owned_crew.has(crew_id)

func buy_rocket(id: String) -> bool:
	if not Fleet.MODELS.has(id) or owns_rocket(id):
		return false
	return _purchase_unlock(owned_rockets, id, int(Fleet.entry(id)["price"]))

func recruit_crew(crew_id: String) -> bool:
	if crew_id not in Crew.PREMIUM_IDS or owns_crew(crew_id):
		return false
	return _purchase_unlock(owned_crew, crew_id, Crew.price(crew_id))

func _purchase_unlock(items: Dictionary, id: String, price: int) -> bool:
	if coins < price:
		return false
	coins -= price
	items[id] = true
	if not save_local():
		coins += price
		items.erase(id)
		return false
	progress_changed.emit()
	return true

func equip_rocket(id: String) -> bool:
	if not owns_rocket(id):
		return false
	var previous: String = active_rocket
	active_rocket = id
	if not save_local():
		active_rocket = previous
		return false
	progress_changed.emit()
	return true

func buy_supply(item: String) -> bool:
	if not supplies.has(item) or int(supplies[item]) >= 20 or coins < supply_price(item):
		return false
	return _update_supply(item, 1, supply_price(item))

func use_supply(item: String) -> bool:
	if not supplies.has(item) or int(supplies[item]) <= 0:
		return false
	return _update_supply(item, -1, 0)

func _update_supply(item: String, change: int, price: int) -> bool:
	var count: int = int(supplies[item])
	supplies[item] = count + change
	coins -= price
	if not save_local():
		supplies[item] = count
		coins += price
		return false
	progress_changed.emit()
	return true

func can_repair_checkpoint(planet: String) -> bool:
	return planet_unlocked(planet) and int(supplies.get("repair_kit", 0)) > 0 and str(landing_checkpoint.get("planet", "")) == planet and not landing_checkpoint.is_empty()

func repair_lander_checkpoint(planet: String) -> bool:
	if not can_repair_checkpoint(planet):
		return false
	if not use_supply("repair_kit"):
		return false
	return begin_landing(planet, true)

func confirm_crew() -> bool:
	if not ready_crew():
		return false
	var previous: bool = crew_confirmed
	crew_confirmed = true
	if not save_local():
		crew_confirmed = previous
		return false
	return true

func assign_crew(role: String, crew_id: String) -> bool:
	if not Crew.GROUPS.has(role):
		return false
	if crew_id not in Crew.members(role) or not owns_crew(crew_id):
		return false
	var previous_member: String = crew_slots[role]
	var previous_selection: String = selected_astronaut
	var was_confirmed: bool = crew_confirmed
	crew_slots[role] = crew_id
	crew_confirmed = false
	if role == "Flight Cadets":
		selected_astronaut = crew_id
	if not save_local():
		crew_slots[role] = previous_member
		selected_astronaut = previous_selection
		crew_confirmed = was_confirmed
		return false
	progress_changed.emit()
	return true

func ready_crew() -> bool:
	for role: String in Crew.GROUPS:
		if not crew_slots.has(role) or str(crew_slots[role]) not in Crew.members(role) or not owns_crew(str(crew_slots[role])):
			return false
	return true

func pilot_name() -> String:
	return str(Crew.profile_for(str(crew_slots.get("Rocket Pilots", "ayiiga")))["name"])

func begin_photo_expedition(target: String) -> bool:
	# Offline, no external assets loaded at runtime. Gas/ice giants use flybys.
	if target not in Expedition.DESTINATIONS:
		return false
	if not planet_unlocked(target):
		return false
	destination_planet = target
	current_mission = "photo_expedition_" + target
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(PHOTO_EXPEDITION)
	return true

func expedition_checkpoint_path(target: String) -> String:
	return "user://gigaorbit_photo_checkpoint_v1.json" if target == "moon" else "user://gigaorbit_photo_%s_v1.json" % target

func replay_expedition(target: String) -> void:
	if target != "moon" and (target not in Expedition.DESTINATIONS or not planet_unlocked(target)):
		return
	var checkpoint: String = expedition_checkpoint_path(target)
	if FileAccess.file_exists(checkpoint) and DirAccess.remove_absolute(checkpoint) != OK:
		return
	attempted_pickups.erase(target)
	if target == "moon":
		start_earth_launch()
	else:
		begin_photo_expedition(target)

func start_earth_launch() -> void:
	# A new flight replaces the Moon flight checkpoint but keeps career progress.
	attempted_pickups.erase("moon")
	destination_planet = "moon"
	current_mission = "photo_fresh_launch"
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(PHOTO_MISSION)

# The campaign only advances after the actual expedition, not a landing alone.
func next_campaign_destination() -> String:
	if not moon_eva_complete or "Lunar Flag Explorer" not in badges or "Lunar Repair Specialist" not in badges:
		return "moon"
	for target: String in Expedition.DESTINATIONS:
		if planet_unlocked(target) and "Photo Explorer: " + Expedition.title(target) not in badges:
			return target
	return ""

func prepare_campaign_next() -> String:
	# Earn the required Mars hardware after all three Moon objectives rather
	# than silently spending the player's coins.
	if moon_eva_complete and "Lunar Flag Explorer" in badges and "Lunar Repair Specialist" in badges:
		upgrades["engine"] = maxi(2, int(upgrades.get("engine", 1)))
		upgrades["landing_gear"] = maxi(2, int(upgrades.get("landing_gear", 1)))
	var target: String = next_campaign_destination()
	if target == "moon":
		destination_planet = "moon"
		current_mission = "photo_fresh_launch"
	elif target != "":
		destination_planet = target
		current_mission = "photo_expedition_" + target
	else:
		current_mission = "expedition_log"
	save_local()
	progress_changed.emit()
	return target

const STAGE_AWARDS: Dictionary = {
	"launch": ["Excellent launching!", 25, 10],
	"cloud": ["Brilliant atmospheric ascent!", 15, 5],
	"booster": ["Superb booster separation!", 30, 15],
	"core": ["Outstanding core stage separation!", 30, 15],
	"orbit": ["Magnificent orbital insertion!", 40, 20],
	"transfer25": ["Excellent trajectory!", 10, 5],
	"transfer50": ["Fantastic halfway milestone!", 15, 10],
	"transfer75": ["Superb interplanetary navigation!", 20, 10],
	"approach": ["Brilliant planetary approach!", 25, 15],
	"landing": ["Outstanding safe landing!", 50, 25],
	"scan0": ["Excellent scientific discovery!", 15, 20],
	"scan1": ["Brilliant sample collection!", 15, 20],
	"scan2": ["Outstanding science work!", 15, 20],
	"flag": ["Proud achievement: Ghana flag planted!", 25, 15]
}
var stage_awards_claimed: Dictionary = {}

# First clear per destination/stage; saves currency and claim in one transaction.
# Replays still celebrate success, but cannot farm first-clear bonuses.
func award_stage(target: String, stage: String, praise: String = "") -> String:
	if (target != "earth" and not Expedition.RECORDS.has(target)) or not STAGE_AWARDS.has(stage):
		return ""
	var award: Array = STAGE_AWARDS[stage]
	var caption: String = str(award[0]) if praise.is_empty() else praise
	var key: String = target + ":" + stage
	if stage_awards_claimed.has(key):
		return caption + " · Milestone already rewarded"
	var cash: int = int(award[1])
	var science: int = int(award[2])
	stage_awards_claimed[key] = true
	coins += cash
	science_points += science
	if not save_local():
		stage_awards_claimed.erase(key)
		coins -= cash
		science_points -= science
		return caption + " · Reward not saved; retry later"
	progress_changed.emit()
	return "%s · +%d coins · +%d science points" % [caption, cash, science]

func pickup_logged(target: String, index: int) -> bool:
	return (attempted_pickups.get(target, {}) as Dictionary).has(str(index))

func claim_flight_pickup(target: String, index: int) -> bool:
	if not Expedition.RECORDS.has(target) or index < 0 or index > 5 or pickup_logged(target, index):
		return false
	var attempt: Dictionary = attempted_pickups.get(target, {})
	var key: String = "%s:%d" % [target, index]
	var earned: int = 0
	if not flight_pickups.has(key):
		if index == 1 and int(supplies.get("fuel_cell", 0)) >= 20:
			return false
		flight_pickups[key] = true
		match index:
			0, 2, 4:
				earned = 25
				coins += earned
			1: supplies["fuel_cell"] = int(supplies.get("fuel_cell", 0)) + 1
			3, 5: science_points += 20
	attempt[str(index)] = earned
	attempted_pickups[target] = attempt
	save_local()
	progress_changed.emit()
	return true

func flight_tally(target: String, total: int) -> String:
	var attempt: Dictionary = attempted_pickups.get(target, {})
	var earned: int = 0
	for value: Variant in attempt.values():
		earned += int(value)
	return "FLIGHT +%d COINS · %d/%d PICKUPS" % [earned, attempt.size(), total]

func record_discovery(target: String, index: int) -> bool:
	if not Expedition.RECORDS.has(target) or index < 0 or index >= 3:
		return false
	var key: String = "%s:%d" % [target, index]
	if discoveries.has(key):
		return false
	discoveries[key] = true
	save_local()
	return true

func expedition_xp() -> int:
	var total: int = 0
	for record: Dictionary in expedition_records.values():
		total += int(record.get("xp", 0))
	return total

func record_expedition(target: String, grade: String, fuel: float, run_id: String) -> String:
	var record: Dictionary = expedition_records.get(target, {})
	if record.get("last_run") == run_id:
		return ""
	var first_clear: bool = int(record.get("flights", 0)) == 0
	var payout: String = ""
	if first_clear:
		var route_index: int = Expedition.DESTINATIONS.find(target)
		var award_coins: int = 450 + (route_index + 1) * 45
		var xp: int = 200 + (route_index + 1) * 30
		coins += award_coins
		record["xp"] = xp
		payout = "+%d COINS · +%d XP" % [award_coins, xp]
	var medal: int = 3 if grade in ["S", "A+", "A"] else (2 if grade == "B" else 1)
	if medal > int(record.get("medal", 0)):
		record["medal"] = medal
		payout = ("GOLD" if medal == 3 else ("SILVER" if medal == 2 else "BRONZE")) + " MEDAL" + ("\n" + payout if first_clear else "")
	record["last_run"] = run_id
	var best_grade: String = str(record.get("grade", ""))
	if best_grade.is_empty() or grade < best_grade:
		record["grade"] = grade
	record["fuel"] = maxf(float(record.get("fuel", 0.0)), fuel)
	record["flights"] = int(record.get("flights", 0)) + 1
	expedition_records[target] = record
	save_local()
	return payout

func next_photo_destination() -> String:
	# Preserve earned progress; do not skip required Moon/Mars milestones.
	if not bool(completed_planets.get("moon", false)):
		return "moon"
	for target in Expedition.DESTINATIONS:
		if planet_unlocked(target) and not bool(completed_planets.get(target, false)):
			return target
	return "moon"

func begin_transfer(planet: String) -> bool:
	if not ready_crew() or not planet_unlocked(planet):
		return false
	if planet == "mars":
		# The Mars selection now enters the actual photo-landing mission,
		# not the legacy transfer scene made from untextured 3D spheres.
		return begin_photo_expedition("mars")
	destination_planet = planet
	# Moon uses the photographic 2.5D playable transfer/landing instead of the
	# legacy scene with untextured blue and white sphere planets.
	current_mission = "photo_transfer_moon" if planet == "moon" else "transfer_" + planet
	checkpoint_revive = false
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(PHOTO_MISSION if planet == "moon" else TRANSFER)
	return true

func begin_landing(planet: String, using_checkpoint: bool = false) -> bool:
	if not planet_unlocked(planet) or not ready_crew():
		return false
	destination_planet = planet
	current_mission = "landing_" + planet
	checkpoint_revive = using_checkpoint
	if not using_checkpoint:
		landing_checkpoint = {}
	landing_attempts[planet] = int(landing_attempts.get(planet, 0)) + 1
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(LANDING)
	return true

func begin_moon_eva() -> bool:
	if not bool(completed_planets.get("moon", false)):
		return false
	current_mission = "eva_moon"
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(MOON_EVA)
	return true

func collect_moon_sample() -> void:
	if not bool(completed_planets.get("moon", false)) or moon_eva_sample_collected:
		return
	moon_eva_sample_collected = true
	save_local()
	progress_changed.emit()

func complete_moon_eva() -> bool:
	if not moon_eva_sample_collected or not bool(completed_planets.get("moon", false)):
		return false
	moon_eva_sample_collected = false
	moon_eva_position = [0.0, 1.5, 4.0]
	if not moon_eva_complete:
		moon_eva_complete = true
		science_points += 125
		coins += 200
		if "Lunar Field Scientist" not in badges:
			badges.append("Lunar Field Scientist")
	save_local()
	progress_changed.emit()
	return true

func save_moon_eva_position(pos: Vector3) -> void:
	moon_eva_position = [clampf(pos.x, -60.0, 60.0), maxf(0.5, pos.y), clampf(pos.z, -60.0, 60.0)]
	save_local()

func save_landing_checkpoint(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var updated: Dictionary = snapshot.duplicate(true)
	updated["planet"] = destination_planet
	landing_checkpoint = updated
	save_local()

func can_revive(planet: String) -> bool:
	return coins >= 150 and str(landing_checkpoint.get("planet", "")) == planet and not landing_checkpoint.is_empty()

func revive_lander(planet: String) -> bool:
	if not can_revive(planet) or not planet_unlocked(planet):
		return false
	coins -= 150
	return begin_landing(planet, true)

func award_landing(planet: String, grade: String, soft_landing: bool) -> void:
	if not soft_landing or planet not in ["moon", "mars"]:
		return
	var score: Dictionary = {"S": 5, "A+": 4, "A": 3, "B": 2, "C": 1}
	var prior: String = str(landing_grades.get(planet, ""))
	if score.get(grade, 0) > score.get(prior, 0):
		landing_grades[planet] = grade
	if not bool(completed_planets.get(planet, false)):
		completed_planets[planet] = true
		var mission: Dictionary = MissionManager.missions.get("landing_" + planet, {})
		var rewards: Dictionary = mission.get("first_clear_reward", {})
		coins += int(rewards.get("coins", 800 if planet == "moon" else 1400))
		science_points += int(rewards.get("science_points", 350 if planet == "moon" else 600))
		var title: String = str(rewards.get("badge", "Lunar Explorer" if planet == "moon" else "Mars Pathfinder"))
		if title not in badges:
			badges.append(title)
	else:
		coins += 50
	save_local()
	progress_changed.emit()

func new_game() -> void:
	# Optional training replay must not erase previously earned grades, coins or unlocks.
	current_mission = "training_001"
	objective_index = 0
	training_complete = false
	checkpoint_position = [0.0, 1.5, 10.0]
	# Player workshop designs are deliberately preserved across a new training run.
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(TRAINING)

## One-tap first flight. Training remains an optional learning mission.
func new_rocket_game() -> void:
	if not crew_confirmed:
		get_tree().change_scene_to_file("res://scenes/ui/crew_screen.tscn")
		return
	current_mission = "launch_001"
	flight_step = 0
	# A replay does not take away an already earned orbit or completed planet.
	flight_complete = flight_complete or flight_rewards_claimed
	flight_checkpoint = {}
	objective_index = 0
	training_complete = false
	checkpoint_position = [0.0, 1.5, 10.0]
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(FLIGHT)

func restart_training() -> void:
	current_mission = "training_001"
	objective_index = 0
	training_complete = false
	checkpoint_position = [0.0, 1.5, 10.0]
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(TRAINING)

func continue_game() -> bool:
	if not can_continue():
		return false
	load_local()
	active_session = true
	var destination: String = TRAINING
	if current_mission.begins_with("photo_expedition_") and planet_unlocked(destination_planet):
		destination = PHOTO_EXPEDITION
	elif current_mission in ["photo_earth_moon", "photo_transfer_moon", "photo_fresh_launch"]:
		destination = PHOTO_MISSION
	elif current_mission == "expedition_log":
		destination = "res://scenes/ui/expedition_log.tscn"
	elif current_mission == "launch_001":
		destination = FLIGHT
	elif current_mission == "comet_001" and flight_complete:
		destination = COMETS
	elif current_mission.begins_with("landing_") and planet_unlocked(destination_planet):
		if str(landing_checkpoint.get("planet", "")) == destination_planet:
			checkpoint_revive = true
		destination = LANDING
	elif current_mission.begins_with("transfer_") and planet_unlocked(destination_planet):
		if destination_planet == "moon":
			# Continue an older saved Moon transfer in the photo-led scene.
			current_mission = "photo_transfer_moon"
			destination = PHOTO_MISSION
		else:
			destination = TRANSFER
	elif current_mission == "eva_moon" and bool(completed_planets.get("moon", false)):
		destination = PHOTO_MISSION
	get_tree().change_scene_to_file(destination)
	return true

func can_continue() -> bool:
	return bool(SaveStore.load_data().get("has_started", false))

func save_local() -> bool:
	var payload: Dictionary = {
		"profile": profile_name,
		"crew_slots": crew_slots,
		"crew_confirmed": crew_confirmed,
		"coins": coins,
		"owned_rockets": owned_rockets,
		"owned_crew": owned_crew,
		"active_rocket": active_rocket,
		"flight_pickups": flight_pickups,
		"stage_awards_claimed": stage_awards_claimed,
		"attempted_pickups": attempted_pickups,
		"discoveries": discoveries,
		"expedition_records": expedition_records,
		"completed_planets": completed_planets,
		"landing_grades": landing_grades,
		"landing_attempts": landing_attempts,
		"badges": badges,
		"upgrades": upgrades,
		"supplies": supplies,
		"destination_planet": destination_planet,
		"landing_checkpoint": landing_checkpoint,
		"moon_eva_complete": moon_eva_complete,
		"moon_eva_sample_collected": moon_eva_sample_collected,
		"moon_eva_position": moon_eva_position,
		"comet_best": comet_best,
		"comet_completed": comet_completed,
		"comet_clear_count": comet_clear_count,
		"selected_astronaut": selected_astronaut,
		"flight_step": flight_step,
		"flight_complete": flight_complete,
		"flight_rewards_claimed": flight_rewards_claimed,
		"flight_checkpoint": flight_checkpoint,
		"has_started": has_started,
		"mission": current_mission,
		"objective_index": objective_index,
		"training_complete": training_complete,
		"science_points": science_points,
		"checkpoint_position": checkpoint_position,
		"mission_rewards_claimed": mission_rewards_claimed,
		"rocket_design": rocket_design,
		"settings": settings
	}
	return SaveStore.save_data(payload)

func load_local() -> void:
	var data: Dictionary = SaveStore.load_data()
	if data.is_empty():
		return
	profile_name = str(data.get("profile", "Explorer"))
	owned_rockets = _load_unlocks(data.get("owned_rockets", {}), Fleet.IDS)
	owned_crew = _load_unlocks(data.get("owned_crew", {}), Crew.PREMIUM_IDS)
	var selected_rocket: String = str(data.get("active_rocket", Fleet.STARTER))
	active_rocket = selected_rocket if owns_rocket(selected_rocket) else Fleet.STARTER
	crew_slots = {"Flight Cadets": "nambe", "Rocket Pilots": "ayiiga", "Science Explorers": "zuuri"}
	var saved_crew: Variant = data.get("crew_slots", {})
	if saved_crew is Dictionary:
		for role: String in Crew.GROUPS:
			var member_id: String = str(saved_crew.get(role, crew_slots[role]))
			if member_id in Crew.members(role) and owns_crew(member_id):
				crew_slots[role] = member_id
	crew_confirmed = bool(data.get("crew_confirmed", false))
	coins = maxi(0, int(data.get("coins", 250)))
	stage_awards_claimed = {}
	var saved_stage_awards: Variant = data.get("stage_awards_claimed", {})
	if saved_stage_awards is Dictionary:
		var award_targets: Array = Expedition.RECORDS.keys()
		if not award_targets.has("earth"):
			award_targets.append("earth")
		for award_target: String in award_targets:
			for stage: String in STAGE_AWARDS:
				var award_key: String = award_target + ":" + stage
				if saved_stage_awards.get(award_key, false) == true:
					stage_awards_claimed[award_key] = true
	flight_pickups = {}
	var saved_pickups: Variant = data.get("flight_pickups", {})
	if saved_pickups is Dictionary:
		for target: String in Expedition.RECORDS:
			for index: int in range(6):
				var key: String = "%s:%d" % [target, index]
				if bool(saved_pickups.get(key, false)):
					flight_pickups[key] = true
	attempted_pickups = {}
	discoveries = {}
	expedition_records = {}
	var attempts: Variant = data.get("attempted_pickups", {})
	var records: Variant = data.get("expedition_records", {})
	var known: Variant = data.get("discoveries", {})
	for target: String in Expedition.RECORDS:
		if attempts is Dictionary and attempts.get(target) is Dictionary:
			attempted_pickups[target] = {}
			for index: int in range(6):
				var key: String = str(index)
				if attempts[target].has(key):
					attempted_pickups[target][key] = clampi(int(attempts[target][key]), 0, 25)
		if records is Dictionary and records.get(target) is Dictionary:
			expedition_records[target] = records[target]
		if known is Dictionary:
			for index: int in range(3):
				var key: String = "%s:%d" % [target, index]
				if bool(known.get(key, false)):
					discoveries[key] = true
	var saved_completions: Variant = data.get("completed_planets", {})
	if saved_completions is Dictionary:
		for planet: String in Expedition.RECORDS:
			completed_planets[planet] = bool(saved_completions.get(planet, false))
	var grades_data: Variant = data.get("landing_grades", {})
	if grades_data is Dictionary:
		landing_grades = grades_data
	var attempts_data: Variant = data.get("landing_attempts", {})
	if attempts_data is Dictionary:
		landing_attempts = attempts_data
	var badges_data: Variant = data.get("badges", [])
	if badges_data is Array:
		badges.clear()
		for item: Variant in badges_data:
			badges.append(str(item))
	var saved_supplies: Variant = data.get("supplies", {})
	if saved_supplies is Dictionary:
		for item: String in supplies:
			supplies[item] = clampi(int(saved_supplies.get(item, 0)), 0, 20)
	var saved_upgrades: Variant = data.get("upgrades", {})
	if saved_upgrades is Dictionary:
		for item: String in upgrades:
			upgrades[item] = clampi(int(saved_upgrades.get(item, 1)), 1, 3)
	destination_planet = str(data.get("destination_planet", "moon"))
	var recovered_landing: Variant = data.get("landing_checkpoint", {})
	if recovered_landing is Dictionary:
		landing_checkpoint = recovered_landing
	moon_eva_complete = bool(data.get("moon_eva_complete", false))
	moon_eva_sample_collected = bool(data.get("moon_eva_sample_collected", false))
	var eva_pos: Variant = data.get("moon_eva_position", [])
	if eva_pos is Array and eva_pos.size() == 3:
		moon_eva_position = eva_pos
	comet_best = maxi(0, int(data.get("comet_best", 0)))
	comet_completed = bool(data.get("comet_completed", false))
	comet_clear_count = maxi(0, int(data.get("comet_clear_count", 0)))
	selected_astronaut = Crew.normalize_id(str(data.get("selected_astronaut", "nambe")))
	if not owns_crew(selected_astronaut):
		selected_astronaut = "nambe"
	# Legacy single-astronaut profiles become the cadet role automatically.
	if not data.has("crew_slots"):
		crew_slots["Flight Cadets"] = selected_astronaut if selected_astronaut in Crew.GROUPS["Flight Cadets"] else "nambe"
	flight_step = clampi(int(data.get("flight_step", 0)), 0, 3)
	flight_complete = bool(data.get("flight_complete", false))
	flight_rewards_claimed = bool(data.get("flight_rewards_claimed", false))
	var loaded_flight: Variant = data.get("flight_checkpoint", {})
	if loaded_flight is Dictionary:
		flight_checkpoint = loaded_flight
	has_started = bool(data.get("has_started", false))
	current_mission = str(data.get("mission", "training_001"))
	objective_index = clampi(int(data.get("objective_index", 0)), 0, 3)
	training_complete = bool(data.get("training_complete", false))
	science_points = maxi(0, int(data.get("science_points", 0)))
	var saved_position: Variant = data.get("checkpoint_position", [])
	if saved_position is Array and saved_position.size() == 3:
		checkpoint_position = saved_position
	mission_rewards_claimed = bool(data.get("mission_rewards_claimed", false))
	var saved_rocket: Variant = data.get("rocket_design", {})
	if saved_rocket is Dictionary:
		rocket_design = saved_rocket
	var saved_settings: Variant = data.get("settings", {})
	if saved_settings is Dictionary:
		settings.merge(saved_settings, true)

func _load_unlocks(saved: Variant, allowed: Array[String]) -> Dictionary:
	var restored: Dictionary = {}
	if saved is Dictionary:
		for id: String in allowed:
			if saved.get(id, false) == true:
				restored[id] = true
	return restored

func set_astronaut(crew_id: String) -> void:
	if not owns_crew(crew_id):
		return
	selected_astronaut = crew_id
	save_local()
	progress_changed.emit()

func next_astronaut() -> void:
	var ids: Array[String] = Crew.IDS.duplicate()
	for crew_id: String in Crew.PREMIUM_IDS:
		if owns_crew(crew_id):
			ids.append(crew_id)
	set_astronaut(ids[(ids.find(selected_astronaut) + 1) % ids.size()])

func start_launch_mission(reset_flight: bool = false) -> void:
	# Boarding and launching are available to all players; training is optional.
	current_mission = "launch_001"
	if reset_flight or flight_checkpoint.is_empty():
		flight_step = 0
		flight_complete = flight_complete or flight_rewards_claimed
		flight_checkpoint = {}
	# Reward protection deliberately survives retries.
	has_started = true
	active_session = true
	save_local()
	get_tree().change_scene_to_file(FLIGHT)

func record_flight_step(new_step: int) -> void:
	if new_step != flight_step + 1:
		return
	flight_step = new_step
	if flight_step == 3:
		flight_complete = true
		if not flight_rewards_claimed:
			science_points += 150
			coins += 300
			if "Earth Orbiter" not in badges:
				badges.append("Earth Orbiter")
			flight_rewards_claimed = true
	save_local()
	progress_changed.emit()

func start_comet_mission() -> void:
	if not flight_complete:
		return
	current_mission = "comet_001"
	active_session = true
	has_started = true
	save_local()
	get_tree().change_scene_to_file(COMETS)

func record_comet_result(dodged: int, cleared: bool) -> void:
	comet_best = maxi(comet_best, maxi(0, dodged))
	if cleared:
		comet_clear_count += 1
		if not comet_completed:
			comet_completed = true
			science_points += 80
	save_local()
	progress_changed.emit()

func save_flight_checkpoint(snapshot: Dictionary) -> void:
	flight_checkpoint = snapshot.duplicate(true)
	save_local()

func mark_objective(target_index: int) -> void:
	if objective_index != target_index or training_complete:
		return
	objective_index += 1
	if objective_index >= 3:
		training_complete = true
		if not mission_rewards_claimed:
			science_points += 50
			mission_rewards_claimed = true
	save_local()
	progress_changed.emit()

func apply_settings() -> void:
	Engine.max_fps = int(settings.get("target_fps", 30))
	var master_bus: int = AudioServer.get_bus_index("Master")
	var master_level: float = clampf(float(settings.get("volume", 0.7)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(0.0001, master_level)))
	AudioServer.set_bus_mute(master_bus, master_level <= 0.0)
	var quality: int = clampi(int(settings.get("graphics", 0)), 0, 2)
	get_tree().root.scaling_3d_scale = [0.70, 0.85, 1.0][quality]
	get_tree().root.msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	settings_changed.emit()

func save_settings() -> void:
	apply_settings()
	save_local()

func save_checkpoint(position: Vector3) -> void:
	checkpoint_position = [position.x, position.y, position.z]
	save_local()

func erase_progress() -> void:
	SaveStore.delete_all_saves()
	for target: String in Expedition.RECORDS:
		var checkpoint: String = expedition_checkpoint_path(target)
		if FileAccess.file_exists(checkpoint):
			DirAccess.remove_absolute(checkpoint)
	objective_index = 0
	training_complete = false
	flight_step = 0
	flight_complete = false
	flight_rewards_claimed = false
	flight_checkpoint = {}
	selected_astronaut = "nambe"
	crew_slots = {"Flight Cadets": "nambe", "Rocket Pilots": "ayiiga", "Science Explorers": "zuuri"}
	crew_confirmed = false
	coins = 250
	stage_awards_claimed.clear()
	owned_rockets.clear()
	owned_crew.clear()
	active_rocket = Fleet.STARTER
	flight_pickups = {}
	attempted_pickups = {}
	discoveries = {}
	expedition_records = {}
	completed_planets = {"moon": false, "mars": false}
	landing_grades = {}
	landing_attempts = {"moon": 0, "mars": 0}
	badges = []
	upgrades = {"engine": 1, "fuel": 1, "landing_gear": 1}
	supplies = {"fuel_cell": 0, "repair_kit": 0}
	destination_planet = "moon"
	landing_checkpoint = {}
	checkpoint_revive = false
	moon_eva_complete = false
	moon_eva_sample_collected = false
	moon_eva_position = [0.0, 1.5, 4.0]
	science_points = 0
	comet_best = 0
	comet_completed = false
	comet_clear_count = 0
	active_session = false
	has_started = false
	progress_changed.emit()
