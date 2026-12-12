extends Control
## Every setting takes effect immediately and persists to user://.
const UI = preload("res://scripts/ui/space_ui.gd")
var _quality: OptionButton
var _fps: OptionButton
var _master: HSlider
var _music_volume: HSlider
var _voice_volume: HSlider
var _camera_mode: OptionButton
var _camera_zoom: HSlider
var _sound_volume: HSlider
var _music_on: CheckBox
var _sound_on: CheckBox
var _voice_on: CheckBox
var _assist: CheckBox
var _invert: CheckBox
var _debug: CheckBox
var _feedback: Label
var _delete_confirm: bool = false
var _delete_button: Button
var _loading: bool = true
var _save_timer: Timer
var _radio_preview: AudioStreamPlayer
var _preview_index: int = 0
const RADIO_PREVIEWS: Array[String] = ["liftoff", "earth_orbit", "touchdown"]

func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.35
	add_child(_save_timer)
	_save_timer.timeout.connect(_flush_settings)
	_radio_preview = AudioStreamPlayer.new()
	add_child(_radio_preview)
	var frame: Dictionary = UI.menu_frame(self, "Settings", _menu)
	var col: VBoxContainer = frame["body"]
	var groups: GridContainer = UI.menu_grid(col, 2, 386)
	var flight: VBoxContainer = _settings_group(groups, "Flight & display")
	var audio: VBoxContainer = _settings_group(groups, "Audio")
	_quality = _choice(flight, "GRAPHICS QUALITY", ["Low — smoothest", "Medium", "High"], clampi(int(GameState.settings.get("graphics", 0)), 0, 2))
	_fps = _choice(flight, "FRAME RATE", ["30 FPS · battery saver", "60 FPS · faster"], 1 if int(GameState.settings.get("target_fps", 30)) == 60 else 0)
	_master = _slider(audio, "MASTER VOLUME", "volume", 0.70)
	_music_on = _checkbox(audio, "AFRICAN-INSPIRED MUSIC", "music_enabled", true)
	_music_volume = _slider(audio, "MUSIC VOLUME", "music_volume", 0.35)
	_sound_on = _checkbox(audio, "ROCKET / ALERT SOUND", "sound_enabled", true)
	_sound_volume = _slider(audio, "SOUND EFFECTS VOLUME", "sound_volume", 0.65)
	_voice_on = _checkbox(audio, "SHIP SPEAKER / RADIO", "voice_enabled", true)
	_voice_volume = _slider(audio, "MISSION CONTROL VOICE VOLUME", "voice_volume", 0.8)
	_camera_mode = _choice(flight, "CAMERA VIEW", ["Chase", "Cockpit", "External", "Wide"], maxi(0, ["chase", "cockpit", "external", "wide"].find(str(GameState.settings.get("camera_mode", "chase")))))
	_camera_zoom = _slider(flight, "CAMERA ZOOM", "camera_zoom", 1.0)
	_camera_zoom.min_value = 0.7
	_camera_zoom.max_value = 1.7
	_camera_zoom.step = 0.1
	_assist = _checkbox(flight, "BEGINNER GUIDED FLIGHT", "assisted_controls", true)
	_invert = _checkbox(flight, "INVERT CAMERA", "camera_inverted", false)
	_debug = _checkbox(flight, "PERFORMANCE STATS", "debug_overlay", false)
	_feedback = UI.label("Settings are stored locally on this device.", 15, Color("8bd9bb"))
	col.add_child(_feedback)
	var buttons: HBoxContainer = UI.row()
	col.add_child(buttons)
	var test_sound: Button = UI.button("TEST ROCKET SOUND")
	buttons.add_child(test_sound)
	test_sound.pressed.connect(_test_sound)
	var test_radio: Button = UI.button("TEST SHIP SPEAKER · RADIO PREVIEW")
	buttons.add_child(test_radio)
	test_radio.pressed.connect(_test_radio)
	var bottom: HBoxContainer = UI.row()
	col.add_child(bottom)
	var save: Button = UI.button("SAVE SETTINGS", true)
	bottom.add_child(save)
	save.pressed.connect(_save)
	var defaults: Button = UI.button("RESET SETTINGS")
	bottom.add_child(defaults)
	defaults.pressed.connect(_restore_defaults)
	_delete_button = UI.button("DELETE LOCAL PROGRESS (CONFIRM TWICE)")
	col.add_child(_delete_button)
	_delete_button.pressed.connect(_delete_save)
	_loading = false
	_connect_inputs()

func _settings_group(grid: GridContainer, title: String) -> VBoxContainer:
	var panel: PanelContainer = UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(panel)
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 9)
	panel.add_child(fields)
	fields.add_child(UI.label(title, 23, UI.ACCENT))
	return fields

func _setting_row(stack: VBoxContainer, title: String) -> VBoxContainer:
	# Stack every caption ABOVE its input. This cannot collapse captions into
	# one-character-wide vertical text at narrow Android display sizes.
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(row)
	var caption: Label = UI.label(title, 16)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	return row

func _choice(grid: VBoxContainer, title: String, options: Array[String], selected_index: int) -> OptionButton:
	var row: VBoxContainer = _setting_row(grid, title)
	var choice: OptionButton = OptionButton.new()
	for label: String in options:
		choice.add_item(label)
	choice.select(selected_index)
	choice.custom_minimum_size = Vector2(0, 48)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(choice)
	return choice

func _slider(grid: VBoxContainer, title: String, key: String, default_value: float) -> HSlider:
	var row: VBoxContainer = _setting_row(grid, title)
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(0, 44)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameState.settings.get(key, default_value))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	if key != "camera_zoom":
		var readout: Label = UI.label("%d%%" % roundi(slider.value * 100.0), 15, UI.ACCENT)
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(readout)
		slider.value_changed.connect(func(value: float) -> void: readout.text = "%d%%" % roundi(value * 100.0))
	return slider

func _checkbox(grid: VBoxContainer, title: String, key: String, default_value: bool) -> CheckBox:
	var row: VBoxContainer = _setting_row(grid, title)
	var toggle: CheckBox = CheckBox.new()
	toggle.button_pressed = bool(GameState.settings.get(key, default_value))
	toggle.custom_minimum_size = Vector2(0, 44)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(toggle)
	return toggle

func _connect_inputs() -> void:
	for selection: OptionButton in [_quality, _fps, _camera_mode]:
		selection.item_selected.connect(func(_index: int) -> void: _save())
	for slider: HSlider in [_master, _music_volume, _sound_volume, _voice_volume, _camera_zoom]:
		slider.value_changed.connect(func(_value: float) -> void: _save())
	for toggle: CheckBox in [_music_on, _sound_on, _voice_on, _assist, _invert, _debug]:
		toggle.toggled.connect(func(_value: bool) -> void: _save())

func _save() -> void:
	if _loading:
		return
	GameState.settings["graphics"] = _quality.selected
	GameState.settings["target_fps"] = 60 if _fps.selected == 1 else 30
	GameState.settings["volume"] = _master.value
	GameState.settings["music_enabled"] = _music_on.button_pressed
	GameState.settings["music_volume"] = _music_volume.value
	GameState.settings["sound_enabled"] = _sound_on.button_pressed
	GameState.settings["sound_volume"] = _sound_volume.value
	GameState.settings["voice_enabled"] = _voice_on.button_pressed
	GameState.settings["voice_volume"] = _voice_volume.value
	GameState.settings["camera_mode"] = ["chase", "cockpit", "external", "wide"][_camera_mode.selected]
	GameState.settings["camera_zoom"] = _camera_zoom.value
	GameState.settings["assisted_controls"] = _assist.button_pressed
	GameState.settings["camera_inverted"] = _invert.button_pressed
	GameState.settings["debug_overlay"] = _debug.button_pressed
	GameState.apply_settings()
	if is_instance_valid(_radio_preview):
		_radio_preview.volume_db = linear_to_db(maxf(0.0001, _voice_volume.value))
		if not _voice_on.button_pressed or _voice_volume.value <= 0.0 or _master.value <= 0.0:
			_radio_preview.stop()
	_save_timer.start()
	_feedback.text = "✓ Changes applied. Autosaving…"

func _flush_settings() -> void:
	if not _loading:
		GameState.save_settings()
		_feedback.text = "✓ Settings saved offline."

func _restore_defaults() -> void:
	_loading = true
	var defaults: Dictionary = GameState.DEFAULT_SETTINGS
	_quality.select(int(defaults["graphics"]))
	_fps.select(0)
	_master.value = float(defaults["volume"])
	_music_on.button_pressed = bool(defaults["music_enabled"])
	_music_volume.value = float(defaults["music_volume"])
	_sound_on.button_pressed = bool(defaults["sound_enabled"])
	_sound_volume.value = float(defaults["sound_volume"])
	_voice_on.button_pressed = bool(defaults["voice_enabled"])
	_voice_volume.value = float(defaults["voice_volume"])
	_camera_mode.select(0)
	_camera_zoom.value = float(defaults["camera_zoom"])
	_assist.button_pressed = bool(defaults["assisted_controls"])
	_invert.button_pressed = bool(defaults["camera_inverted"])
	_debug.button_pressed = bool(defaults["debug_overlay"])
	_loading = false
	_save()
	_feedback.text = "Default settings restored and saved."

func _test_sound() -> void:
	GameAudio.effect("launch")
	_feedback.text = "Rocket test played." if _sound_on.button_pressed else "Turn on ROCKET / ALERT SOUND to hear the test."

func _test_radio() -> void:
	if not _voice_on.button_pressed or _voice_volume.value <= 0.0 or _master.value <= 0.0:
		_feedback.text = "Enable radio and increase voice/master volume to preview."
		return
	_radio_preview.stop()
	DisplayServer.tts_stop()
	var key: String = RADIO_PREVIEWS[_preview_index % RADIO_PREVIEWS.size()]
	_preview_index += 1
	var path: String = "res://assets/audio/mission_radio/" + key + ".ogg"
	if not ResourceLoader.exists(path):
		_feedback.text = "Bundled radio preview unavailable."
		return
	_radio_preview.stream = load(path) as AudioStream
	if _radio_preview.stream == null:
		_feedback.text = "Radio preview could not be loaded."
		return
	_radio_preview.volume_db = linear_to_db(maxf(0.0001, _voice_volume.value))
	_radio_preview.play()
	_feedback.text = "Offline radio preview: " + key.replace("_", " ").capitalize()

func _menu() -> void:
	_save()
	_save_timer.stop()
	_flush_settings()
	get_tree().change_scene_to_file(GameState.MENU)

func _delete_save() -> void:
	if not _delete_confirm:
		_delete_confirm = true
		_delete_button.text = "TAP AGAIN TO CONFIRM DELETE"
		_feedback.text = "This permanently deletes saved missions, scores and crew selection."
		return
	GameState.erase_progress()
	_delete_confirm = false
	_delete_button.text = "DELETE LOCAL PROGRESS (CONFIRM TWICE)"
	_feedback.text = "Progress deleted. Your current sound settings remain active."

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if is_instance_valid(_radio_preview):
			_radio_preview.stop()
		if not is_instance_valid(_save_timer):
			return
		_save_timer.stop()
		_flush_settings()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_menu()
