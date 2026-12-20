extends Node
class_name SfxSynth

## Procedural Tactile SFX Synthesizer (Pickup Clunk, Stunt Chime, Delivery Fanfare, Alert Buzz, Radio Squelch)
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

func play_target_lock() -> void:
	_play_tones([1046.5, 1396.9], 0.032, 0.14)

func play_radio_squelch() -> void:
	if _player == null:
		return
	var rate: int = 22050
	var chirp_samples: int = int(0.032 * float(rate))
	var burst_samples: int = int(0.048 * float(rate))
	var total_samples: int = chirp_samples + burst_samples
	var data: PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)

	var idx: int = 0
	for s: int in chirp_samples:
		var t: float = float(s) / float(rate)
		var env: float = 1.0 - (float(s) / float(chirp_samples))
		var sample_val: float = (sin(TAU * 1480.0 * t) * 0.65 + sin(TAU * 2220.0 * t) * 0.35) * 0.18 * env
		var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
		data[idx] = pcm & 0xFF
		data[idx + 1] = (pcm >> 8) & 0xFF
		idx += 2

	var lfsr: int = 1337
	for s: int in burst_samples:
		lfsr = (lfsr * 1103515245 + 12345) & 0x7FFFFFFF
		var noise: float = (float(lfsr % 2000) / 1000.0) - 1.0
		var env: float = 1.0 - (float(s) / float(burst_samples))
		var sample_val: float = noise * 0.09 * env * env
		var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
		data[idx] = pcm & 0xFF
		data[idx + 1] = (pcm >> 8) & 0xFF
		idx += 2

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_player.stream = wav
	_player.play()

func _play_tones(freqs: Array, step_sec: float, amp: float) -> void:
	if _player == null:
		return
	var rate: int = 22050
	var step_samples: int = int(step_sec * float(rate))
	var total_samples: int = step_samples * freqs.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)

	var idx: int = 0
	for n_i: int in freqs.size():
		var f: float = float(freqs[n_i])
		for s: int in step_samples:
			var t: float = float(s) / float(rate)
			var env: float = 1.0 - (float(s) / float(step_samples))
			env = pow(env, 0.55)
			var sample_val: float = (sin(TAU * f * t) * 0.72 + sin(TAU * f * 2.0 * t) * 0.28) * amp * env
			var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
			data[idx] = pcm & 0xFF
			data[idx + 1] = (pcm >> 8) & 0xFF
			idx += 2

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_player.stream = wav
	_player.play()
