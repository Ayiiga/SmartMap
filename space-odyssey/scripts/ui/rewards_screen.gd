extends Control
## All virtual awards are earned offline. No real-world cash prizes.
const UI = preload("res://scripts/ui/space_ui.gd")

func _ready() -> void:
	var frame: Dictionary = UI.menu_frame(self, "Trophies & Awards", _back)
	var details: VBoxContainer = frame["body"]
	var balance: Label = UI.label("%d coins  ·  %d science  ·  %d XP" % [GameState.coins, GameState.science_points, GameState.expedition_xp()], 22, UI.ACCENT)
	details.add_child(balance)
	for planet: String in ["earth", "moon", "mars"]:
		var title: String = planet.to_upper()
		var status: String = "EARTH ORBIT COMPLETE" if GameState.flight_complete else "NOT REACHED"
		var grade: String = "MISSION AWARD"
		if planet != "earth":
			status = "LANDED" if bool(GameState.completed_planets.get(planet, false)) else "LOCKED / UNFINISHED"
			grade = str(GameState.landing_grades.get(planet, "—"))
		var box: PanelContainer = UI.panel()
		details.add_child(box)
		var row: HBoxContainer = UI.row()
		box.add_child(row)
		var result: Label = UI.label("%s   ·   %s" % [title, status], 21, Color("f4c86a") if status in ["LANDED", "EARTH ORBIT COMPLETE"] else UI.MUTED)
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(result)
		row.add_child(UI.menu_caption("BEST GRADE  %s" % grade, 18, UI.ACCENT))
		if planet != "earth":
			row.add_child(UI.menu_caption("ATTEMPTS %d" % int(GameState.landing_attempts.get(planet, 0)), 17, UI.MUTED))
	details.add_child(UI.label("TROPHIES AND BADGES", 27, Color("f4c86a")))
	if GameState.badges.is_empty():
		details.add_child(UI.label("Finish Earth orbit, the Moon landing or Mars landing to earn your first trophy.", 18, UI.MUTED))
	else:
		for badge: String in GameState.badges:
			details.add_child(UI.label("🏆  %s" % badge, 22, UI.ACCENT))
	details.add_child(UI.label("GRADES: S (stellar) · A+ · A · B · C. Grades depend on touchdown speed, drift, landing accuracy and remaining fuel.", 16, UI.MUTED))
	var buttons: HBoxContainer = UI.row()
	details.add_child(buttons)
	var workshop: Button = UI.button("UPGRADE ROCKET", true)
	buttons.add_child(workshop)
	workshop.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/workshop_screen.tscn"))

func _back() -> void:
	get_tree().change_scene_to_file(GameState.MENU)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
