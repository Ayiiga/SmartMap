extends RefCounted
## Translate catalogued rotation and diameter into sound. Pitch represents
## diameter, pulse rate represents rotation period, and falling pulses mark retrograde rotation.
const BODY_DATA: Dictionary = {
	"moon": Vector2(3475, 655.7), "mercury": Vector2(4879, 1407.6),
	"venus": Vector2(12104, -5832.5), "mars": Vector2(6792, 24.6),
	"ceres": Vector2(939, 9.1), "europa": Vector2(3122, 85.2),
	"jupiter": Vector2(142984, 9.9), "saturn": Vector2(120536, 10.7),
	"titan": Vector2(5150, 382.7), "uranus": Vector2(51118, -17.2),
	"neptune": Vector2(49528, 16.1), "pluto": Vector2(2376, -153.3),
	"arrokoth": Vector2(36, 15.9),
	"io": Vector2(3643, 42.5), "ganymede": Vector2(5268, 171.7),
	"enceladus": Vector2(504, 32.9), "triton": Vector2(2707, -141.0),
	"charon": Vector2(1212, 153.3),
}
const SAMPLE_RATE: int = 12000

static func for_body(target: String) -> AudioStreamWAV:
	if not BODY_DATA.has(target):
		return null
	var data: Vector2 = BODY_DATA[target]
	var pitch: float = clampf(108.0 * pow(data.x / 36.0, 0.20), 108.0, 570.0)
	var rate: float = clampf(6.0 - log(absf(data.y)) * 0.57, 1.05, 4.8)
	var direction: float = signf(data.y)
	var samples: int = SAMPLE_RATE * 2
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var phase: float = 0.0
	for i in range(samples):
		var t: float = float(i) / SAMPLE_RATE
		var pulse: float = fposmod(t * rate, 1.0)
		phase += TAU * pitch * (1.0 + 0.10 * direction * (pulse - 0.5)) / SAMPLE_RATE
		var envelope: float = sin(PI * pulse) * minf(1.0, minf(t, 2.0 - t) * 9.0)
		pcm.encode_s16(i * 2, roundi((sin(phase) + 0.18 * sin(phase * 2.0)) * envelope * 7600.0))
	return _stream(pcm)

static func engine() -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(SAMPLE_RATE * 2)
	for i in range(SAMPLE_RATE):
		var t: float = float(i) / SAMPLE_RATE
		var rumble: float = sin(TAU * 51.0 * t) * 0.50 + sin(TAU * 67.0 * t) * 0.25
		var vibration: float = sin(TAU * 119.0 * t) * sin(TAU * 17.0 * t)
		pcm.encode_s16(i * 2, roundi((rumble + vibration * 0.25) * 7400.0))
	var stream := _stream(pcm)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = SAMPLE_RATE
	return stream

static func _stream(pcm: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream
