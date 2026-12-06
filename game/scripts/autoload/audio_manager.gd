extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 8

var muted: bool = false:
	set(value):
		muted = value
		sfx_muted = value
		music_muted = value
		_update_music_state()

var music_muted: bool = false:
	set(value):
		music_muted = value
		_update_music_state()

var sfx_muted: bool = false

var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _current_track: String = ""
var _next_player: int = 0


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	_music_player.volume_db = -11.0
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

	_build_all_sfx()
	_build_all_music()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for p in _players:
		p.stop()
		p.stream = null
	_sfx_cache.clear()
	_music_cache.clear()


func play_sfx(sfx_name: String) -> void:
	if muted or sfx_muted or _is_headless_audio():
		return
	var stream: AudioStreamWAV = _sfx_cache.get(sfx_name)
	if stream == null:
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = stream
	player.play()


func play_music(track: String) -> void:
	if track == "stop" or track.is_empty():
		_current_track = ""
		if _music_player != null:
			_music_player.stop()
		return
	if track == _current_track and _music_player != null and _music_player.playing:
		return
	_current_track = track
	if music_muted or muted or _is_headless_audio():
		return
	var stream: AudioStreamWAV = _music_cache.get(track)
	if stream == null:
		stream = _music_cache.get("menu")
	if stream != null and _music_player != null:
		_music_player.stream = stream
		_music_player.play()


func set_music_muted(val: bool) -> void:
	music_muted = val


func set_sfx_muted(val: bool) -> void:
	sfx_muted = val


func _update_music_state() -> void:
	if _music_player == null:
		return
	if music_muted or muted or _is_headless_audio():
		_music_player.stop()
	elif not _current_track.is_empty():
		var stream: AudioStreamWAV = _music_cache.get(_current_track, _music_cache.get("menu"))
		if stream != null:
			_music_player.stream = stream
			_music_player.play()


func _on_music_finished() -> void:
	if _music_player == null or music_muted or muted or _current_track.is_empty() or _is_headless_audio():
		return
	_music_player.play()


func _is_headless_audio() -> bool:
	return DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy"


func _build_all_sfx() -> void:
	_sfx_cache["jump"] = _make_boing_sweep(260.0, 620.0, 0.17, 0.36)
	_sfx_cache["bop"] = _make_sweep(440.0, 720.0, 0.12, 0.44, "triangle")
	_sfx_cache["pickup"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.50], 0.055, 0.34)
	_sfx_cache["drop"] = _make_sweep(350.0, 175.0, 0.15, 0.35, "triangle")
	_sfx_cache["push"] = _make_noise_thump(0.15, 0.28)
	_sfx_cache["sparkle"] = _make_arpeggio([783.99, 987.77, 1174.66, 1567.98, 1975.53], 0.05, 0.28)
	_sfx_cache["ui_click"] = _make_sweep(680.0, 920.0, 0.05, 0.28, "sine")
	_sfx_cache["fanfare"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.10, 0.38)
	_sfx_cache["oops"] = _make_sweep(340.0, 145.0, 0.30, 0.36, "saw")


func _build_all_music() -> void:
	# Cheerful looping Bluey-style marimba + warm bass progressions (each ~3.2s seamless loop)
	_music_cache["menu"] = _make_music_loop(
		[523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.00, 783.99, 523.25, 659.25, 783.99, 1046.50, 880.00, 783.99, 659.25, 587.33],
		[130.81, 130.81, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 196.00, 196.00],
		0.22
	)
	_music_cache["house"] = _make_music_loop(
		[587.33, 739.99, 880.00, 739.99, 659.25, 783.99, 987.77, 880.00, 587.33, 659.25, 739.99, 880.00, 987.77, 880.00, 739.99, 659.25],
		[146.83, 146.83, 146.83, 146.83, 164.81, 164.81, 196.00, 196.00, 146.83, 146.83, 146.83, 146.83, 196.00, 196.00, 220.00, 196.00],
		0.23
	)
	_music_cache["playground"] = _make_music_loop(
		[659.25, 783.99, 987.77, 1046.50, 987.77, 783.99, 659.25, 783.99, 698.46, 880.00, 1046.50, 1174.66, 1046.50, 880.00, 783.99, 698.46],
		[130.81, 130.81, 196.00, 196.00, 164.81, 164.81, 196.00, 196.00, 174.61, 174.61, 220.00, 220.00, 196.00, 196.00, 196.00, 130.81],
		0.19
	)
	_music_cache["creek"] = _make_music_loop(
		[523.25, 587.33, 659.25, 783.99, 659.25, 587.33, 523.25, 440.00, 523.25, 659.25, 783.99, 880.00, 783.99, 659.25, 587.33, 523.25],
		[130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 174.61, 174.61, 196.00, 130.81],
		0.24
	)
	_music_cache["beach"] = _make_music_loop(
		[587.33, 659.25, 880.00, 783.99, 659.25, 587.33, 523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 880.00, 783.99, 659.25, 587.33],
		[146.83, 146.83, 196.00, 196.00, 130.81, 130.81, 174.61, 174.61, 164.81, 164.81, 220.00, 220.00, 196.00, 196.00, 146.83, 146.83],
		0.25
	)
	_music_cache["minigame"] = _make_music_loop(
		[523.25, 659.25, 783.99, 1046.50, 783.99, 659.25, 587.33, 783.99, 659.25, 783.99, 987.77, 1174.66, 987.77, 880.00, 783.99, 659.25],
		[130.81, 196.00, 130.81, 196.00, 146.83, 196.00, 146.83, 196.00, 164.81, 220.00, 164.81, 220.00, 174.61, 196.00, 196.00, 130.81],
		0.17
	)


func _make_music_loop(melody: Array, bass: Array, step_sec: float) -> AudioStreamWAV:
	var step_samples := int(SAMPLE_RATE * step_sec)
	var total := step_samples * melody.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var m_phase := 0.0
	var b_phase := 0.0
	var idx := 0
	for s in melody.size():
		var mf := float(melody[s])
		var bf := float(bass[s % bass.size()])
		for i in step_samples:
			var t := float(i) / float(maxi(step_samples - 1, 1))
			m_phase += TAU * mf / float(SAMPLE_RATE)
			b_phase += TAU * bf / float(SAMPLE_RATE)
			var m_env := (1.0 - t * 0.72) * minf(1.0, t * 14.0)
			var b_env := (1.0 - t * 0.45) * minf(1.0, t * 10.0)
			var marimba := (sin(m_phase) * 0.75 + sin(m_phase * 2.0) * 0.18 + sin(m_phase * 3.0) * 0.07) * m_env * 0.24
			var warm_bass := (sin(b_phase) * 0.8 + sin(b_phase * 2.0) * 0.2) * b_env * 0.18
			_write_i16(data, idx, marimba + warm_bass)
			idx += 1
	var wav := _to_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


func _make_boing_sweep(f_start: float, f_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1))
		var freq := lerpf(f_start, f_end, sqrt(t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(PI * t) * (1.0 - 0.25 * t)
		var s := (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * env * volume
		_write_i16(data, i, s)
	return _to_wav(data)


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
