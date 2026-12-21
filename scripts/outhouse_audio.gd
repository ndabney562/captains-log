extends AudioStreamPlayer3D
class_name OuthouseSpatialAudio

## Spatial 3D outhouse door knock: a muffled thud, rendered once, that gets frantic as panic climbs.
## Mounted inside the outhouse, so it naturally attenuates with distance.

const KNOCK_HZ := 118.0
const KNOCK_SECONDS := 0.085

var _outhouse: OuthouseZone
var _knock_timer: float = 2.0

func _ready() -> void:
	_outhouse = get_parent() as OuthouseZone
	max_distance = 32.0
	unit_size = 5.0
	stream = DroneAudioSynth.make_wav(knock_samples())

static func knock_samples() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(KNOCK_SECONDS * DroneAudioSynth.SAMPLE_RATE))
	var env := 1.0
	for i in out.size():
		var thud := sin(TAU * KNOCK_HZ * i / DroneAudioSynth.SAMPLE_RATE) * 0.75 + (randf() * 2.0 - 1.0) * 0.25
		out[i] = thud * env * 0.65
		env *= 0.9965
	return out

func _process(delta: float) -> void:
	if _outhouse == null or _outhouse.panic_level <= 45.0:
		return
	_knock_timer -= delta
	if _knock_timer <= 0.0:
		var urgency := clampf((_outhouse.panic_level - 45.0) / 55.0, 0.0, 1.0)
		_knock_timer = lerpf(2.2, 0.42, urgency)
		play()
