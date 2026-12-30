extends Node

# Self-contained offline Audio & Haptics manager for Unwritten: The Gravedigger's Crown.
# Generates ambient hurdy-gurdy/drone music and crisp combat/UI SFX procedurally so it works
# immediately on Android with zero missing audio files and stays silent/safe in headless CI.

var _music_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _is_headless: bool = false
var _music_phase: float = 0.0
var _active_track: String = "gallowmere"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_headless = (DisplayServer.get_name() == "headless")
	if _is_headless:
		return

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	add_child(_sfx_player)

	set_track("gallowmere")


func apply_volumes() -> void:
	if _is_headless:
		return
	var m_vol: float = clampf(float(GameState.music_volume), 0.0, 1.0)
	var s_vol: float = clampf(float(GameState.sfx_volume), 0.0, 1.0)
	if _music_player != null:
		_music_player.volume_db = -80.0 if m_vol <= 0.01 else linear_to_db(m_vol * 0.24)
	if _sfx_player != null:
		_sfx_player.volume_db = -80.0 if s_vol <= 0.01 else linear_to_db(s_vol * 0.65)


func set_track(track_id: String) -> void:
	_active_track = track_id
	if _is_headless or _music_player == null:
		return
	apply_volumes()
	var base_hz: float = 110.0
	var fifth_hz: float = 164.81
	if track_id == "tourney":
		base_hz = 130.81
		fifth_hz = 196.0
	elif track_id == "vaunt":
		base_hz = 116.54
		fifth_hz = 174.61
	elif track_id == "vault":
		base_hz = 82.41
		fifth_hz = 123.47
	elif track_id == "spire":
		base_hz = 146.83
		fifth_hz = 220.0
	elif track_id == "ending":
		base_hz = 174.61
		fifth_hz = 261.63
	elif track_id == "title":
		base_hz = 98.0
		fifth_hz = 146.83
	_music_player.stream = _synth_drone_loop(base_hz, fifth_hz, 4.0)
	if not _music_player.playing:
		_music_player.play()


func play_sfx(kind: String) -> void:
	if _is_headless or _sfx_player == null:
		return
	apply_volumes()
	var s_vol: float = float(GameState.sfx_volume)
	if s_vol <= 0.01:
		return
	var wav: AudioStreamWAV = null
	match kind:
		"swing":
			wav = _synth_tone(210.0, 95.0, 0.11, 0.25, true)
		"hit":
			wav = _synth_tone(140.0, 52.0, 0.14, 0.48, true)
		"guard":
			wav = _synth_tone(620.0, 310.0, 0.14, 0.42, false)
		"parry":
			wav = _synth_tone(1040.0, 740.0, 0.28, 0.55, false)
		"dodge":
			wav = _synth_tone(320.0, 140.0, 0.12, 0.22, true)
		"gravefire":
			wav = _synth_tone(190.0, 72.0, 0.34, 0.50, true)
		"hollow_bell":
			wav = _synth_tone(196.0, 192.0, 0.85, 0.62, false)
		"defeat":
			wav = _synth_tone(165.0, 62.0, 0.72, 0.52, false)
		"ui":
			wav = _synth_tone(520.0, 640.0, 0.06, 0.22, false)
	if wav != null:
		_sfx_player.stream = wav
		_sfx_player.play()


func vibrate(ms: int) -> void:
	if _is_headless or not GameState.vibration_enabled:
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(maxi(10, ms))


func _synth_drone_loop(hz_a: float, hz_b: float, dur_sec: float) -> AudioStreamWAV:
	var rate: int = 16000
	var count: int = int(rate * dur_sec)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var lfo: float = 0.72 + 0.28 * sin(t * TAU * 0.25)
		var s: float = (sin(t * TAU * hz_a) * 0.45 + sin(t * TAU * hz_b) * 0.30 + sin(t * TAU * hz_a * 2.0) * 0.10) * lfo
		var pcm: int = clampi(int(s * 16000.0), -32767, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _synth_tone(hz_start: float, hz_end: float, dur_sec: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var rate: int = 16000
	var count: int = maxi(16, int(rate * dur_sec))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var u: float = float(i) / float(count)
		var env: float = pow(1.0 - u, 1.8)
		var freq: float = lerpf(hz_start, hz_end, u)
		phase += TAU * freq / float(rate)
		var sample: float = sin(phase)
		if add_noise:
			sample = sample * 0.65 + randf_range(-0.35, 0.35)
		var pcm: int = clampi(int(sample * env * amp * 32767.0), -32767, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
