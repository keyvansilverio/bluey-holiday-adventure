extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 8

var muted: bool = false
var _sfx_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)
	_build_all_sfx()


func play_sfx(sfx_name: String) -> void:
	if muted:
		return
	var stream: AudioStreamWAV = _sfx_cache.get(sfx_name)
	if stream == null:
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = stream
	player.play()


func _build_all_sfx() -> void:
	_sfx_cache["jump"] = _make_sweep(260.0, 580.0, 0.16, 0.35, "sine")
	_sfx_cache["bop"] = _make_sweep(420.0, 660.0, 0.11, 0.42, "triangle")
	_sfx_cache["pickup"] = _make_arpeggio([523.25, 659.25, 783.99], 0.065, 0.36)
	_sfx_cache["drop"] = _make_sweep(340.0, 180.0, 0.14, 0.34, "triangle")
	_sfx_cache["push"] = _make_noise_thump(0.14, 0.25)
	_sfx_cache["sparkle"] = _make_arpeggio([783.99, 987.77, 1174.66, 1567.98], 0.06, 0.28)
	_sfx_cache["ui_click"] = _make_sweep(640.0, 860.0, 0.055, 0.28, "sine")
	_sfx_cache["fanfare"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.50], 0.11, 0.38)
	_sfx_cache["oops"] = _make_sweep(330.0, 150.0, 0.28, 0.36, "saw")


func _make_sweep(f_start: float, f_end: float, duration: float, volume: float, wave_type: String) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1))
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(PI * t) * (1.0 - 0.35 * t)
		var sample_val := _sample_wave(phase, wave_type) * env * volume
		_write_i16(data, i, sample_val)
	return _to_wav(data)


func _make_arpeggio(freqs: Array, note_len: float, volume: float) -> AudioStreamWAV:
	var note_samples := int(SAMPLE_RATE * note_len)
	var total := note_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var idx := 0
	for f in freqs:
		var phase := 0.0
		var freq := float(f)
		for i in note_samples:
			var t := float(i) / float(maxi(note_samples - 1, 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t) * minf(1.0, t * 10.0)
			var sample_val := (sin(phase) * 0.75 + sin(phase * 2.0) * 0.25) * env * volume
			_write_i16(data, idx, sample_val)
			idx += 1
	return _to_wav(data)


func _make_noise_thump(duration: float, volume: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var lp := 0.0
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1))
		var env := (1.0 - t) * (1.0 - t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var thump := sin(TAU * 95.0 * t * duration) * 0.5
		_write_i16(data, i, (lp * 0.7 + thump * 0.3) * env * volume)
	return _to_wav(data)


func _sample_wave(phase: float, wave_type: String) -> float:
	match wave_type:
		"triangle":
			return 2.0 * absf(2.0 * (phase / TAU - floorf(phase / TAU + 0.5))) - 1.0
		"saw":
			return 2.0 * (phase / TAU - floorf(phase / TAU + 0.5))
		_:
			return sin(phase)


func _write_i16(buf: PackedByteArray, sample_idx: int, val: float) -> void:
	var clamped := clampi(int(val * 32767.0), -32767, 32767)
	buf.encode_s16(sample_idx * 2, clamped)


func _to_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	return wav
