extends Control
## Flight crews include one cadet, one pilot and one science explorer.
const UI = preload("res://scripts/ui/space_ui.gd")
const Crew = preload("res://scripts/player/crew_catalog.gd")
var _cards: Dictionary = {}
var _panels: Dictionary = {}
var _summary: Label
var _confirm: Button
var _wallet: Label
var _recruitment_message: Label

func _ready() -> void:
	var frame: Dictionary = UI.menu_frame(self, "Astronauts", _back)
	var header: HBoxContainer = frame["header"]
	_wallet = UI.menu_caption("", 18, Color("ffda89"))
	_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_wallet)

	var columns: VBoxContainer = frame["body"]
	var hint: Label = UI.label("Select one astronaut for each role.", 17, UI.MUTED)
	columns.add_child(hint)
	for role: String in Crew.GROUPS:
		columns.add_child(UI.menu_caption(role, 23, UI.ACCENT))
		var grid: GridContainer = UI.menu_grid(columns, 5, 190)
		for crew_id: String in Crew.members(role):
			_add_astronaut(grid, role, crew_id)

	var footer: PanelContainer = UI.panel()
	var layout: VBoxContainer = frame["layout"]
	layout.add_child(footer)
	var footer_row: HBoxContainer = UI.row()
	footer.add_child(footer_row)
	var feedback := VBoxContainer.new()
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(feedback)
	_summary = UI.label("", 17)
	feedback.add_child(_summary)
	_recruitment_message = UI.label("", 16, Color("efcf77"))
	feedback.add_child(_recruitment_message)
	_recruitment_message.hide()
	_confirm = UI.button("Save crew", true)
	footer_row.add_child(_confirm)
	_confirm.pressed.connect(_save_crew)
	_refresh()

func _add_astronaut(grid: GridContainer, role: String, crew_id: String) -> void:
	var profile: Dictionary = Crew.profile_for(crew_id)
	var panel: PanelContainer = UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(panel)
	_panels[crew_id] = panel
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)
	var portrait: TextureRect = UI.menu_image(Crew.portrait(crew_id), Vector2(100, 105))
	stack.add_child(portrait)
	var name: Label = UI.menu_caption(str(profile["name"]), 19)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(name)
	var button: Button = UI.button("")
	button.custom_minimum_size = Vector2(134, 50)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_disabled_color", Color("c2cde0"))
	stack.add_child(button)
	button.pressed.connect(_select.bind(role, crew_id))
	_cards[role + ":" + crew_id] = button

func _select(role: String, crew_id: String) -> void:
	if GameState.owns_crew(crew_id):
		if GameState.assign_crew(role, crew_id):
			_recruitment_message.hide()
		else:
			_recruitment_message.text = "Could not save your crew selection."
			_recruitment_message.show()
	else:
		var name: String = str(Crew.profile_for(crew_id)["name"])
		if GameState.recruit_crew(crew_id):
			GameAudio.effect("success")
			_recruitment_message.text = "%s recruited. Choose %s to add them to your crew." % [name, name]
		else:
			_recruitment_message.text = "Recruitment unavailable. Check your coin balance."
		_recruitment_message.show()
	_refresh()

func _refresh() -> void:
	_wallet.text = "GAME COINS: %d" % GameState.coins
	var names: Array[String] = []
	for role: String in ["Flight Cadets", "Rocket Pilots", "Science Explorers"]:
		var chosen: String = str(GameState.crew_slots.get(role, ""))
		names.append(str(Crew.profile_for(chosen)["name"]))
		for crew_id: String in Crew.members(role):
			var button: Button = _cards[role + ":" + crew_id]
			var selected: bool = chosen == crew_id
			var panel: PanelContainer = _panels[crew_id]
			var style: StyleBoxFlat = UI.panel_style()
			if selected:
				style.border_color = Color("edbc66")
				style.set_border_width_all(2)
				style.bg_color = Color("1b2940")
			panel.add_theme_stylebox_override("panel", style)
			if GameState.owns_crew(crew_id):
				button.text = "Selected  ✓" if selected else "Choose"
				button.disabled = selected
			else:
				button.text = "Recruit · %d COINS" % Crew.price(crew_id)
				button.disabled = GameState.coins < Crew.price(crew_id)
	_summary.text = "YOUR CREW: %s  |  %s  |  %s" % [names[0], names[1], names[2]]
	_confirm.disabled = not GameState.ready_crew()

func _save_crew() -> void:
	if not GameState.ready_crew():
		_summary.text = "Choose one member for each of the three crew roles."
		return
	if not GameState.confirm_crew():
		_recruitment_message.text = "Could not save your crew. Please try again."
		_recruitment_message.show()
		return
	_back()

func _back() -> void:
	get_tree().change_scene_to_file(GameState.MENU)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
