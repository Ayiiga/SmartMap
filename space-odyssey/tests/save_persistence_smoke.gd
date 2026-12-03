extends Node

const Store = preload("res://scripts/core/save_store.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var mode: PackedStringArray = OS.get_cmdline_user_args()
	var failures: Array[String] = []
	var premium: String = Crew.PREMIUM_IDS[0]
	if mode.has("write"):
		var legacy: Dictionary = {"coins": 3000, "has_started": true, "mission": "photo_fresh_launch"}
		var envelope: Dictionary = {"save_version": 1, "checksum": JSON.stringify(legacy).sha256_text(), "payload": legacy}
		var file: FileAccess = FileAccess.open(Store.FILE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(envelope))
		file.close()
		GameState.load_local()
		if GameState.coins != 3000 or not GameState.can_continue():
			failures.append("Legacy integer-valued save did not recover")
		if not GameState.buy_rocket("swift") or not GameState.equip_rocket("swift") or not GameState.recruit_crew(premium):
			failures.append("Fleet or crew purchase could not be saved")
		GameState.supplies["fuel_cell"] = 20
		if GameState.claim_flight_pickup("moon", 1) or GameState.flight_pickups.has("moon:1"):
			failures.append("Full inventory permanently claimed a fuel cell")
		GameState.supplies["fuel_cell"] = 19
		if not GameState.claim_flight_pickup("moon", 1) or GameState.supplies["fuel_cell"] != 20:
			failures.append("Unclaimed fuel cell should be collectible after making room")
		if not GameState.confirm_crew() or not GameState.save_local():
			failures.append("Could not save crew or create identical recovery backup")
		if DirAccess.make_dir_absolute(Store.TEMP_PATH) != OK:
			failures.append("Could not simulate an unwritable save path")
		else:
			GameState.crew_confirmed = false
			if GameState.confirm_crew() or GameState.crew_confirmed:
				failures.append("Crew confirmation succeeded despite a failed save")
			DirAccess.remove_absolute(Store.TEMP_PATH)
	else:
		if not GameState.can_continue() or GameState.current_mission != "photo_fresh_launch":
			failures.append("Saved flight was missing on cold start")
		if GameState.active_rocket != "swift" or not GameState.owns_rocket("swift") or not GameState.owns_crew(premium):
			failures.append("Paid unlock or equipped rocket was lost on cold start")
		if GameState.coins != 3000 - 650 - Crew.price(premium) or GameState.supplies["fuel_cell"] != 20:
			failures.append("Coin balance or fuel inventory was lost on cold start")
		if not GameState.crew_confirmed or not GameState.flight_pickups.has("moon:1"):
			failures.append("Crew confirmation or fuel pickup was lost on cold start")
		var file: FileAccess = FileAccess.open(Store.FILE_PATH, FileAccess.WRITE)
		file.store_string('{"save_version":2,"checksum":"invalid","payload":"{}"}')
		file.close()
		var recovered: Dictionary = Store.load_data()
		if recovered.get("active_rocket") != "swift" or recovered.get("coins") != GameState.coins:
			failures.append("Invalid primary save did not recover from backup")
	for failure: String in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: Offline save persistence ", mode[0])
	get_tree().quit(0 if failures.is_empty() else 1)
