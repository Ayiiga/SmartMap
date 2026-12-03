extends Control

const UI = preload("res://scripts/ui/space_ui.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")
const Fleet = preload("res://scripts/rocket/fleet_catalog.gd")
const GOLD: Color = Color("ffda89")
var _exit_dialog: ConfirmationDialog

func _ready() -> void:
	get_tree().set_quit_on_go_back(false)
	var frame: Dictionary = UI.menu_frame(self, "", _confirm_exit, "Exit")
	var header: HBoxContainer = frame["header"]
	var wordmark: TextureRect = UI.menu_image(preload("res://assets/textures/gigaorbit-wordmark.webp"), Vector2(218, 48))
	wordmark.name = "GigaOrbitWordmark"
	header.add_child(wordmark)
	var balance: Label = UI.menu_caption("%d coins   ·   %d science   ·   %d badges" % [GameState.coins, GameState.science_points, GameState.badges.size()], 18, GOLD)
	balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(balance)

	var content: VBoxContainer = frame["body"]
	_add_launch_panel(content)
	var setup: GridContainer = UI.menu_grid(content, 3, 310)
	_add_crew(setup)
	_add_rocket(setup)
	_add_settings(setup)
	content.add_child(UI.menu_caption("Explore GigaOrbit", 23))
	var navigation: GridContainer = UI.menu_grid(content, 3, 275)
	_add_action(navigation, "Missions & Planets", _open.bind("missions_screen"))
	_add_action(navigation, "Expedition log", _open.bind("expedition_log"))
	_add_action(navigation, "Trophies & Awards", _open.bind("rewards_screen"))
	_add_action(navigation, "Earth training", GameState.new_game)
	_add_action(navigation, "Classic Rocket Pilot", GameState.new_rocket_game)

	_exit_dialog = ConfirmationDialog.new()
	_exit_dialog.title = "Leave GigaOrbit?"
	_exit_dialog.dialog_text = "Saved progress will be ready when you return."
	_exit_dialog.ok_button_text = "Exit game"
	_exit_dialog.get_cancel_button().text = "Keep playing"
	_exit_dialog.confirmed.connect(get_tree().quit)
	add_child(_exit_dialog)

func _add_launch_panel(content: VBoxContainer) -> void:
	var launch_panel: PanelContainer = UI.panel()
	var style: StyleBoxFlat = UI.panel_style()
	style.bg_color = Color(0.045, 0.10, 0.19, 0.93)
	style.border_color = Color("b78946")
	style.content_margin_left = 22
	style.content_margin_top = 16
	style.content_margin_right = 22
	style.content_margin_bottom = 16
	launch_panel.add_theme_stylebox_override("panel", style)
	content.add_child(launch_panel)
	var launch_content := VBoxContainer.new()
	launch_content.add_theme_constant_override("separation", 8)
	launch_panel.add_child(launch_content)
	launch_content.add_child(UI.menu_caption("Mission Control", 18, GOLD))
	var next_target: String = GameState.next_campaign_destination()
	var destination: String = "Choose your next expedition" if next_target.is_empty() else "Next expedition · %s" % GameState.Expedition.title(next_target)
	launch_content.add_child(UI.menu_caption(destination, 34))

	if GameState.can_continue():
		var resume_caption: String = "Open expedition log" if GameState.current_mission == "expedition_log" else "Resume flight"
		_add_action(launch_content, resume_caption, func() -> void: GameState.continue_game(), true, false)
	else:
		_add_action(launch_content, "Launch from Earth", GameState.start_earth_launch, true, false)

func _add_crew(grid: GridContainer) -> void:
	var card: VBoxContainer = _card(grid, "Astronauts")
	var crew_row: HBoxContainer = UI.row()
	crew_row.custom_minimum_size.y = 77
	card.add_child(crew_row)
	for role: String in Crew.GROUPS:
		var crew_id: String = GameState.crew_slots[role]
		var member := VBoxContainer.new()
		member.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crew_row.add_child(member)
		member.add_child(UI.menu_image(Crew.portrait(crew_id), Vector2(52, 52)))
		var callsign: Label = UI.menu_caption(str(Crew.profile_for(crew_id)["name"]), 15, UI.MUTED)
		callsign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		member.add_child(callsign)
	_add_action(card, "Select astronauts", _open.bind("crew_screen"))

func _add_rocket(grid: GridContainer) -> void:
	var card: VBoxContainer = _card(grid, "Rockets")
	var details: HBoxContainer = UI.row()
	details.custom_minimum_size.y = 77
	card.add_child(details)
	details.add_child(UI.menu_image(Fleet.portrait(GameState.active_rocket), Vector2(60, 77)))
	var current: Label = UI.label("%s equipped\nFuel cells  %d  ·  Repair kits  %d" % [
		Fleet.entry(GameState.active_rocket)["name"], GameState.supplies["fuel_cell"], GameState.supplies["repair_kit"]
	], 16, UI.MUTED)
	current.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(current)
	_add_action(card, "Select rocket", _open.bind("workshop_screen"))

func _add_settings(grid: GridContainer) -> void:
	var card: VBoxContainer = _card(grid, "Settings")
	var assisted: bool = bool(GameState.settings.get("assisted_controls", true))
	var summary: Label = UI.label("%s · %d FPS\nAudio, graphics and controls" % [
		"Guided flight" if assisted else "Manual flight", int(GameState.settings.get("target_fps", 30))
	], 16, UI.MUTED)
	summary.custom_minimum_size.y = 77
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(summary)
	_add_action(card, "Open settings", _open.bind("settings_screen"))

func _card(grid: GridContainer, title: String) -> VBoxContainer:
	var tile: PanelContainer = UI.panel()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(tile)
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 9)
	tile.add_child(card)
	card.add_child(UI.menu_caption(title, 24, UI.ACCENT))
	return card

func _add_action(parent: Container, caption: String, callback: Callable, primary: bool = false, fill: bool = true) -> void:
	var action: Button = UI.button(caption, primary)
	action.custom_minimum_size = Vector2(205, 54)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL if fill else Control.SIZE_SHRINK_BEGIN
	parent.add_child(action)
	action.pressed.connect(callback)

func _open(name: String) -> void:
	get_tree().change_scene_to_file("res://scenes/ui/%s.tscn" % name)

func _confirm_exit() -> void:
	if is_instance_valid(_exit_dialog):
		_exit_dialog.popup_centered(Vector2i(370, 168))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_confirm_exit()
