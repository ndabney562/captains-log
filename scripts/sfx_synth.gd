extends Node
class_name SfxSynth

## Procedural Tactile SFX Synthesizer (Pickup Clunk, Stunt Chime, Delivery Fanfare, Alert Buzz)
## Zero external audio dependencies — plays crisp short PCM waveforms via AudioStreamWAV.

var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	add_child(_player)

func play_pickup() -> void:
	_play_tones([320.0, 520.0, 740.0], 0.055, 0.24)

func play_stunt() -> void:
	_play_tones([587.3, 880.0, 1174.7], 0.065, 0.26)

func play_delivery(is_bullseye: bool) -> void:
	if is_bullseye:
		_play_tones([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.075, 0.30)
	else:
		_play_tones([440.0, 554.37, 659.25, 880.0], 0.07, 0.26)

func play_alert() -> void:
	_play_tones([220.0, 165.0], 0.11, 0.28)

func _play_tones(freqs: Array, step_sec: float, amp: float) -> void:
	if _player == null:
		return
	var rate: int = 22050
	var step_samples: int = int(step_sec * float(rate))
	var total_samples: int = step_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var idx: int = 0
	for n_i in freqs.size():
		var f: float = float(freqs[n_i])
		for s in step_samples:
			var t: float = float(s) / float(rate)
			var env: float = 1.0 - (float(s) / float(step_samples))
			env = pow(env, 0.55)
			var sample_val: float = (sin(TAU * f * t) * 0.72 + sin(TAU * f * 2.0 * t) * 0.28) * amp * env
			var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
			data[idx] = pcm & 0xFF
			data[idx + 1] = (pcm >> 8) & 0xFF
			idx += 2

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_player.stream = wav
	_player.play()
