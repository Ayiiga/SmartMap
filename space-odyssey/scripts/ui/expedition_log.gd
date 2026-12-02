extends Control
const UI = preload("res://scripts/ui/space_ui.gd")
const Catalog = preload("res://scripts/core/expedition_catalog.gd")

func _ready() -> void:
	UI.backdrop(self)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var panel := UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var back := UI.button("BACK TO MISSION CONTROL")
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(GameState.MENU))
	column.add_child(back)
	column.add_child(UI.label("EXPEDITION LOG", 34, UI.ACCENT))
	column.add_child(UI.label("%d XP · %d/%d DISCOVERIES" % [GameState.expedition_xp(), GameState.discoveries.size(), Catalog.RECORDS.size() * 3], 18, UI.MUTED))
	_add_destination(column, "moon")
	for target: String in Catalog.DESTINATIONS:
		_add_destination(column, target)

func _add_destination(column: VBoxContainer, target: String) -> void:
	column.add_child(UI.separator())
	var unlocked: bool = target == "moon" or GameState.planet_unlocked(target)
	var record: Dictionary = GameState.expedition_records.get(target, {})
	var completed: bool = int(record.get("flights", 0)) > 0
	var active: bool = GameState.current_mission == "photo_expedition_" + target or (target == "moon" and GameState.current_mission in ["photo_earth_moon", "photo_fresh_launch"])
	var saved_route: bool = FileAccess.file_exists(GameState.expedition_checkpoint_path(target))
	var heading := UI.row()
	column.add_child(heading)
	var title := UI.label(Catalog.title(target), 27)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var action := UI.button("RESUME" if active else ("RESUME" if saved_route else ("REPLAY" if completed else "START")), unlocked)
	action.disabled = not unlocked
	heading.add_child(action)
	action.pressed.connect(_open_destination.bind(target, active, completed and not saved_route))
	if not unlocked:
		if Catalog.FLYBY_PREREQUISITES.has(target):
			var requirement: String = Catalog.title(Catalog.FLYBY_PREREQUISITES[target])
			column.add_child(UI.label("Complete the %s expedition to unlock." % requirement, 16, UI.MUTED))
			return
		column.add_child(UI.label("Unlock after the Neptune expedition." if target in ["ceres", "pluto", "kuiper"] else ("Complete Pluto and the Kuiper Belt." if target == "arrokoth" else "Continue the campaign to unlock."), 16, UI.MUTED))
		return
	var medal: int = clampi(int(record.get("medal", 0)), 0, 3)
	if medal > 0:
		column.add_child(UI.label("%s MEDAL · %d XP" % [["", "BRONZE", "SILVER", "GOLD"][medal], int(record.get("xp", 0))], 18, Color("f5c768")))
	var goal: String = "Replay goal · Finish with 85% fuel." if float(record.get("fuel", 0.0)) < 85.0 else "Fuel goal achieved · Aim for grade A and complete the collection."
	if target in Catalog.SURFACE_DESTINATIONS and str(record.get("grade", "")) != "A":
		goal += " Try a softer landing for grade A."
	column.add_child(UI.label("Best grade %s  ·  Best fuel %.0f%%  ·  %d completed flights\n%s" % [str(record.get("grade", "—")), float(record.get("fuel", 0.0)), int(record.get("flights", 0)), goal], 17, UI.MUTED))
	for index: int in range(3):
		var specimen: Array = Catalog.discovery(target, index)
		var discovered: bool = GameState.discoveries.has("%s:%d" % [target, index])
		var row := UI.row()
		column.add_child(row)
		var image := TextureRect.new()
		if discovered:
			image.texture = Catalog.texture(target, index)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(70, 62)
		row.add_child(image)
		var description := UI.label("%s · %s\n%s" % [specimen[0], Catalog.rarity(index), specimen[2] if discovered else "Undiscovered · " + str(specimen[1]).to_lower()], 17, UI.FG if discovered else UI.MUTED)
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)

func _open_destination(target: String, active: bool, completed: bool) -> void:
	if active:
		GameState.continue_game()
	elif completed:
		GameState.replay_expedition(target)
	elif target == "moon":
		if FileAccess.file_exists(GameState.expedition_checkpoint_path(target)):
			GameState.destination_planet = "moon"
			GameState.current_mission = "photo_earth_moon"
			GameState.save_local()
			GameState.continue_game()
		else:
			GameState.start_earth_launch()
	else:
		GameState.begin_photo_expedition(target)
