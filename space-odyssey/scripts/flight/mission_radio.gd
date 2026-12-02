extends AudioStreamPlayer
## Prerecorded calls play on every supported device, including in airplane mode.
## Replace stale calls as the mission advances; scene exit removes the player.

const Sonification = preload("res://scripts/flight/mission_sonification.gd")
var _engine := AudioStreamPlayer.new()
var _science := AudioStreamPlayer.new()
var _pending_body: String = ""

func _ready() -> void:
	add_child(_engine)
	add_child(_science)
	_engine.stream = Sonification.engine()
	finished.connect(_play_pending_sonification)

func set_thrust(power: float) -> void:
	if power < 0.04 or not bool(GameState.settings.get("sound_enabled", true)):
		_engine.stop()
		return
	var volume: float = float(GameState.settings.get("sound_volume", 0.65))
	_engine.volume_db = linear_to_db(volume * power * (0.27 if playing else 0.48))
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
		_science.volume_db = linear_to_db(float(GameState.settings.get("sound_volume", 0.65)) * 0.8)
		_science.play()

func silence() -> void:
	_pending_body = ""
	stop()
	_engine.stop()
	_science.stop()

const CALLS := "res://assets/audio/mission_radio/"

func announce(key: String) -> void:
	if not bool(GameState.settings.get("voice_enabled", true)):
		return
	var path: String = CALLS + key + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var clip := load(path) as AudioStreamOggVorbis
	if clip == null:
		return
	stop()
	_science.stop()
	stream = clip
	volume_db = linear_to_db(float(GameState.settings.get("voice_volume", 0.8)))
	play()

func _exit_tree() -> void:
	stop()
