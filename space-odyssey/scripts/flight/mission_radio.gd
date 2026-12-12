extends AudioStreamPlayer
## Prerecorded calls play on every supported device, including in airplane mode.
## Replace stale calls as the mission advances; scene exit removes the player.

const Sonification = preload("res://scripts/flight/mission_sonification.gd")
var _engine := AudioStreamPlayer.new()
var _science := AudioStreamPlayer.new()
var _pending_body: String = ""
var _last_key: String = ""
var _last_call_ms: int = -10000
var _call_history: Array[String] = []
const MAX_HISTORY: int = 30
const REPEAT_GUARD_MS: int = 1500
signal call_recorded(key: String)

func _ready() -> void:
	add_child(_engine)
	add_child(_science)
	_engine.stream = Sonification.engine()
	finished.connect(_play_pending_sonification)
	GameState.settings_changed.connect(_sync_radio_settings)
	_sync_radio_settings()

func set_thrust(power: float) -> void:
	power = clampf(power, 0.0, 1.0)
	if power < 0.04 or not bool(GameState.settings.get("sound_enabled", true)):
		_engine.stop()
		return
	var volume: float = float(GameState.settings.get("sound_volume", 0.65))
	_engine.volume_db = linear_to_db(maxf(0.0001, clampf(volume, 0.0, 1.0) * power * (0.27 if playing else 0.48)))
	_engine.pitch_scale = lerpf(0.75, 1.35, power)
	if not _engine.playing:
		_engine.play()

func queue_sonification(target: String) -> void:
	_pending_body = target
	if not playing:
		_play_pending_sonification()

func _play_pending_sonification() -> void:
	if _pending_body.is_empty():
		return
	var target: String = _pending_body
	_pending_body = ""
	if not bool(GameState.settings.get("sound_enabled", true)):
		return
	_science.stream = Sonification.for_body(target)
	if _science.stream != null:
		_science.volume_db = linear_to_db(maxf(0.0001, clampf(float(GameState.settings.get("sound_volume", 0.65)), 0.0, 1.0) * 0.8))
		_science.play()

func silence() -> void:
	_pending_body = ""
	stop()
	_engine.stop()
	_science.stop()

const CALLS := "res://assets/audio/mission_radio/"

func announce(key: String) -> void:
	# Only bundled, valid calls can be recorded or played.
	if key.is_empty() or not key.is_valid_identifier():
		return
	var now: int = Time.get_ticks_msec()
	if key == _last_key and (playing or now - _last_call_ms < REPEAT_GUARD_MS):
		return
	var path: String = CALLS + key + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var clip := load(path) as AudioStreamOggVorbis
	if clip == null:
		return
	_last_key = key
	_last_call_ms = now
	_call_history.append(key)
	if _call_history.size() > MAX_HISTORY:
		_call_history.pop_front()
	call_recorded.emit(key)
	if not bool(GameState.settings.get("voice_enabled", true)):
		return
	stop()
	_science.stop()
	stream = clip
	_sync_radio_settings()
	play()

func recent_calls() -> Array[String]:
	return _call_history.duplicate()

func _sync_radio_settings() -> void:
	volume_db = linear_to_db(maxf(0.0001, clampf(float(GameState.settings.get("voice_volume", 0.8)), 0.0, 1.0)))
	if not bool(GameState.settings.get("voice_enabled", true)):
		stop()
	var effect_volume: float = clampf(float(GameState.settings.get("sound_volume", 0.65)), 0.0, 1.0)
	_science.volume_db = linear_to_db(maxf(0.0001, effect_volume * 0.8))
	if not bool(GameState.settings.get("sound_enabled", true)):
		_engine.stop()
		_science.stop()
		_pending_body = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		silence()

func _exit_tree() -> void:
	silence()
