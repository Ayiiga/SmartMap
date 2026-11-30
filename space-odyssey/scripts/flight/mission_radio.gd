extends AudioStreamPlayer
## Prerecorded calls play on every supported device, including in airplane mode.
## Replace stale calls as the mission advances; scene exit removes the player.

const CALLS := "res://assets/audio/mission_radio/"

func announce(key: String) -> void:
	if not bool(GameState.settings.get("voice_enabled", true)):
		return
	var clip := load(CALLS + key + ".ogg") as AudioStreamOggVorbis
	if clip == null:
		return
	stop()
	stream = clip
	volume_db = linear_to_db(float(GameState.settings.get("voice_volume", 0.8)))
	play()

func _exit_tree() -> void:
	stop()
