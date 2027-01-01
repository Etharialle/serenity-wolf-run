extends Node

signal mute_changed(is_muted: bool)

enum Cue {
	JUMP = 0,
	AIR_HOP = 1,
	POUNCE = 2,
	DIG_IN = 3,
	FROST_WAVE = 4,
	STOMP = 5,
	SHELL_KICK = 6,
	ARMOR_DEFLECT = 7,
	BOSS_STUN = 8,
	BOSS_DEFEAT = 9,
	BLOCK_BREAK = 10,
	POWERUP = 11,
	HURT = 12,
	LIFE_LOST = 13,
	CAVE_WARP = 14,
	GOAL_CLEAR = 15,
	MAP_STEP = 16,
	UI_CONFIRM = 17,
}

enum Track {
	NONE = 0,
	OVERWORLD = 1,
	TRAIL = 2,
	CAVERN = 3,
	BOSS = 4,
}

const SFX_MIX_RATE: int = 22050
const BGM_MIX_RATE: int = 16000
const SFX_POOL_SIZE: int = 8
const BGM_BASE_DB: float = -6.0
const BGM_PAUSED_DB: float = -15.0
const BGM_OUTCOME_DB: float = -30.0
const BGM_SILENT_DB: float = -50.0

var muted: bool = false
var current_track: Track = Track.NONE

var _audio_enabled: bool = true
var _sfx_bus_idx: int = -1
var _bgm_bus_idx: int = -1
var _sfx_cache: Dictionary = {} # int (Cue) -> AudioStreamWAV
var _bgm_cache: Dictionary = {} # int (Track) -> AudioStreamWAV
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_rr_idx: int = 0
var _last_cue_ms: Dictionary = {} # int (Cue) -> int

var _bgm_a: AudioStreamPlayer = null
var _bgm_b: AudioStreamPlayer = null
var _bgm_active_is_a: bool = true
var _bgm_fade_tween: Tween = null
var _bgm_duck_tween: Tween = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_audio_enabled = (AudioServer.get_driver_name() != "Dummy")
	_setup_buses()
	_setup_players()
	_prebake_sfx()

	muted = SaveManager.muted
	_apply_mute_to_master()

	if not SaveManager.save_loaded.is_connected(_on_save_loaded):
		SaveManager.save_loaded.connect(_on_save_loaded)
	if not GameRouter.state_changed.is_connected(_on_router_state_changed):
		GameRouter.state_changed.connect(_on_router_state_changed)
	if not GameRouter.play_mode_changed.is_connected(_on_router_play_mode_changed):
		GameRouter.play_mode_changed.connect(_on_router_play_mode_changed)

	# Kick off title/overworld ambience if already booted onto Title or Overworld
	if GameRouter.app_state == GameRouter.AppState.TITLE or GameRouter.app_state == GameRouter.AppState.OVERWORLD:
		play_music(Track.OVERWORLD)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("audio_mute"):
		get_viewport().set_input_as_handled()
		toggle_mute(true)


func is_audio_enabled() -> bool:
	return _audio_enabled


func is_muted() -> bool:
	return muted


func toggle_mute(show_toast: bool = false) -> void:
	set_muted(not muted, true, show_toast)


func set_muted(value: bool, persist: bool = true, show_toast: bool = false) -> void:
	muted = value
	_apply_mute_to_master()
	SaveManager.muted = muted
	if persist and not SaveManager.recovered_from_corruption:
		SaveManager.write_save()
	mute_changed.emit(muted)
	if show_toast:
		GameRouter.toast_requested.emit("Audio: Muted (F4)" if muted else "Audio: On (F4)")


func _on_save_loaded() -> void:
	if muted != SaveManager.muted:
		muted = SaveManager.muted
		_apply_mute_to_master()
		mute_changed.emit(muted)
	else:
		_apply_mute_to_master()


func _apply_mute_to_master() -> void:
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_mute(0, muted)


func _setup_buses() -> void:
	_sfx_bus_idx = AudioServer.get_bus_index("SFX")
	if _sfx_bus_idx == -1:
		AudioServer.add_bus()
		_sfx_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_sfx_bus_idx, "SFX")
		AudioServer.set_bus_send(_sfx_bus_idx, "Master")
	AudioServer.set_bus_volume_db(_sfx_bus_idx, 0.0)

	_bgm_bus_idx = AudioServer.get_bus_index("BGM")
	if _bgm_bus_idx == -1:
		AudioServer.add_bus()
		_bgm_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bgm_bus_idx, "BGM")
		AudioServer.set_bus_send(_bgm_bus_idx, "Master")
	AudioServer.set_bus_volume_db(_bgm_bus_idx, BGM_BASE_DB)


func _setup_players() -> void:
	for i: int in range(SFX_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxVoice_%d" % i
		p.bus = "SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmVoiceA"
	_bgm_a.bus = "BGM"
	_bgm_a.volume_db = BGM_SILENT_DB
	_bgm_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmVoiceB"
	_bgm_b.bus = "BGM"
	_bgm_b.volume_db = BGM_SILENT_DB
	_bgm_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_b)


func _prebake_sfx() -> void:
	for cue_val: int in Cue.values():
		_sfx_cache[cue_val] = build_sfx_wav(cue_val as Cue)


func get_sfx_stream(cue: Cue) -> AudioStreamWAV:
	if not _sfx_cache.has(int(cue)):
		_sfx_cache[int(cue)] = build_sfx_wav(cue)
	return _sfx_cache[int(cue)] as AudioStreamWAV


func get_bgm_stream(track: Track) -> AudioStreamWAV:
	if track == Track.NONE:
		return null
	if not _bgm_cache.has(int(track)):
		_bgm_cache[int(track)] = build_bgm_wav(track)
	return _bgm_cache[int(track)] as AudioStreamWAV


func play_sfx(cue: Cue, volume_db: float = -4.0) -> void:
	var cue_key: int = int(cue)
	var now_ms: int = Time.get_ticks_msec()
	var min_interval: int = _cue_cooldown_ms(cue)
	if _last_cue_ms.has(cue_key) and (now_ms - int(_last_cue_ms[cue_key])) < min_interval:
		return
	_last_cue_ms[cue_key] = now_ms

	if not _audio_enabled or muted or _sfx_pool.is_empty():
		return

	var stream: AudioStreamWAV = get_sfx_stream(cue)
	if stream == null:
		return

	var voice: AudioStreamPlayer = _pick_sfx_voice()
	var jitter: float = _cue_pitch_jitter(cue)
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = 1.0 + (_rng.randf_range(-jitter, jitter) if jitter > 0.0 else 0.0)
	voice.play()


func play_music(track: Track, crossfade_sec: float = 0.25) -> void:
	if track == current_track:
		return

	var stream: AudioStreamWAV = null
	if track != Track.NONE:
		stream = get_bgm_stream(track)
		if stream == null:
			return

	current_track = track

	if not _audio_enabled:
		return

	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()

	if track == Track.NONE:
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_bgm_fade_tween.set_parallel(true)
		var any_playing: bool = false
		if _bgm_a.playing:
			any_playing = true
			_bgm_fade_tween.tween_property(_bgm_a, "volume_db", BGM_SILENT_DB, crossfade_sec)
		if _bgm_b.playing:
			any_playing = true
			_bgm_fade_tween.tween_property(_bgm_b, "volume_db", BGM_SILENT_DB, crossfade_sec)
		if any_playing:
			_bgm_fade_tween.chain().tween_callback(func() -> void:
				_bgm_a.stop()
				_bgm_b.stop()
			)
		else:
			_bgm_fade_tween.kill()
		return

	var outgoing: AudioStreamPlayer = _bgm_a if _bgm_active_is_a else _bgm_b
	var incoming: AudioStreamPlayer = _bgm_b if _bgm_active_is_a else _bgm_a
	_bgm_active_is_a = not _bgm_active_is_a

	incoming.stream = stream
	incoming.volume_db = BGM_SILENT_DB
	incoming.play()

	_bgm_fade_tween = create_tween()
	_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_fade_tween.set_parallel(true)
	_bgm_fade_tween.tween_property(incoming, "volume_db", 0.0, crossfade_sec)
	if outgoing.playing:
		_bgm_fade_tween.tween_property(outgoing, "volume_db", BGM_SILENT_DB, crossfade_sec)
		_bgm_fade_tween.chain().tween_callback(outgoing.stop)


func _set_bgm_bus_db(target_db: float, duration: float = 0.16) -> void:
	if _bgm_bus_idx < 0:
		return
	if not _audio_enabled:
		AudioServer.set_bus_volume_db(_bgm_bus_idx, target_db)
		return
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	var start_db: float = AudioServer.get_bus_volume_db(_bgm_bus_idx)
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_duck_tween.tween_method(
		func(v: float) -> void: AudioServer.set_bus_volume_db(_bgm_bus_idx, v),
		start_db,
		target_db,
		duration
	)


func _on_router_state_changed(new_state: GameRouter.AppState) -> void:
	if new_state == GameRouter.AppState.TITLE or new_state == GameRouter.AppState.OVERWORLD:
		_set_bgm_bus_db(BGM_BASE_DB, 0.18)
		play_music(Track.OVERWORLD)


func _on_router_play_mode_changed(new_mode: GameRouter.PlayMode) -> void:
	if GameRouter.app_state != GameRouter.AppState.PLAYING:
		return
	if new_mode == GameRouter.PlayMode.PAUSED:
		_set_bgm_bus_db(BGM_PAUSED_DB, 0.14)
	elif new_mode == GameRouter.PlayMode.ACTIVE:
		_set_bgm_bus_db(BGM_BASE_DB, 0.16)
	elif new_mode == GameRouter.PlayMode.LEVEL_COMPLETE:
		_set_bgm_bus_db(BGM_OUTCOME_DB, 0.20)
		play_sfx(Cue.GOAL_CLEAR, -2.5)
	elif new_mode == GameRouter.PlayMode.GAME_OVER:
		_set_bgm_bus_db(BGM_OUTCOME_DB, 0.20)
		play_sfx(Cue.LIFE_LOST, -2.5)


func _pick_sfx_voice() -> AudioStreamPlayer:
	for i: int in range(_sfx_pool.size()):
		var idx: int = (_sfx_rr_idx + i) % _sfx_pool.size()
		if not _sfx_pool[idx].playing:
			_sfx_rr_idx = (idx + 1) % _sfx_pool.size()
			return _sfx_pool[idx]
	var stolen: AudioStreamPlayer = _sfx_pool[_sfx_rr_idx]
	_sfx_rr_idx = (_sfx_rr_idx + 1) % _sfx_pool.size()
	return stolen


static func _cue_cooldown_ms(cue: Cue) -> int:
	match cue:
		Cue.JUMP, Cue.AIR_HOP, Cue.STOMP, Cue.MAP_STEP, Cue.UI_CONFIRM:
			return 60
		Cue.SHELL_KICK, Cue.BLOCK_BREAK:
			return 80
		Cue.ARMOR_DEFLECT:
			return 100
		Cue.POUNCE:
			return 120
		Cue.FROST_WAVE:
			return 150
		Cue.POWERUP, Cue.HURT:
			return 200
		Cue.DIG_IN:
			return 260
		Cue.BOSS_STUN, Cue.CAVE_WARP:
			return 300
		Cue.LIFE_LOST:
			return 400
		Cue.BOSS_DEFEAT, Cue.GOAL_CLEAR:
			return 500
	return 60


static func _cue_pitch_jitter(cue: Cue) -> float:
	match cue:
		Cue.JUMP, Cue.SHELL_KICK, Cue.ARMOR_DEFLECT:
			return 0.05
		Cue.AIR_HOP, Cue.STOMP, Cue.MAP_STEP:
			return 0.06
		Cue.POUNCE, Cue.FROST_WAVE:
			return 0.04
		Cue.DIG_IN, Cue.BLOCK_BREAK:
			return 0.08
		Cue.HURT:
			return 0.03
		Cue.BOSS_STUN:
			return 0.02
	return 0.0


# ------------------------------------------------------------------------------
# Pure deterministic PCM synthesis (16-bit mono AudioStreamWAV)
# ------------------------------------------------------------------------------

static func _make_wav(samples: PackedFloat32Array, mix_rate: int, loop: bool = false) -> AudioStreamWAV:
	var n: int = samples.size()
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var v: int = clampi(int(roundf(s * 32767.0)), -32768, 32767)
		if v < 0:
			v += 65536
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	wav.mix_rate = mix_rate
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func _tri(phase: float) -> float:
	var p: float = fposmod(phase / TAU, 1.0)
	return 4.0 * absf(p - 0.5) - 1.0


static func _saw(phase: float) -> float:
	var p: float = fposmod(phase / TAU, 1.0)
	return 2.0 * p - 1.0


static func _sq(phase: float) -> float:
	return 1.0 if sin(phase) >= 0.0 else -1.0


static func _noise_step(state: int) -> int:
	return int((state * 1103515245 + 12345) & 0x7FFFFFFF)


static func _noise_float(state: int) -> float:
	return (float(state & 0xFFFF) / 32768.0) - 1.0


static func _env_ad(t: float, dur: float, attack: float = 0.008) -> float:
	if t < attack:
		return t / maxf(0.0001, attack)
	var rem: float = maxf(0.0, 1.0 - (t - attack) / maxf(0.0001, dur - attack))
	return rem * rem


static func _synth_notes(notes: Array[float], note_dur: float, mix_rate: int, amp: float, use_tri: bool = true) -> PackedFloat32Array:
	var total_dur: float = float(notes.size()) * note_dur + 0.08
	var n: int = int(total_dur * float(mix_rate))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for ni: int in range(notes.size()):
		var freq: float = notes[ni]
		if freq <= 0.0:
			continue
		var start_i: int = int(float(ni) * note_dur * float(mix_rate))
		var len_s: float = note_dur * 1.35
		var end_i: int = mini(n, start_i + int(len_s * float(mix_rate)))
		var ph: float = 0.0
		var dph: float = TAU * freq / float(mix_rate)
		for i: int in range(start_i, end_i):
			var lt: float = float(i - start_i) / float(mix_rate)
			var e: float = _env_ad(lt, len_s, 0.006)
			var wave: float = (sin(ph) * 0.65 + _tri(ph) * 0.35) if use_tri else (sin(ph) * 0.8 + sin(ph * 2.0) * 0.2)
			out[i] += wave * e * amp
			ph += dph
	return out


static func build_sfx_wav(cue: Cue) -> AudioStreamWAV:
	var sr: int = SFX_MIX_RATE
	var samples: PackedFloat32Array = PackedFloat32Array()
	var nstate: int = 1337 + int(cue) * 7919

	match cue:
		Cue.JUMP:
			var dur: float = 0.11
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(220.0, 520.0, pow(u, 0.72))
				ph += TAU * freq / float(sr)
				samples[i] = (sin(ph) * 0.62 + _tri(ph) * 0.38) * _env_ad(t, dur, 0.005) * 0.58
		Cue.AIR_HOP:
			var dur: float = 0.10
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			var lp: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(420.0, 760.0, u)
				ph += TAU * freq / float(sr)
				nstate = _noise_step(nstate)
				lp = lerpf(lp, _noise_float(nstate), 0.18)
				samples[i] = (sin(ph) * 0.52 + lp * 0.48) * _env_ad(t, dur, 0.004) * 0.52
		Cue.POUNCE:
			var dur: float = 0.13
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			var lp: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(310.0, 155.0, u)
				ph += TAU * freq / float(sr)
				nstate = _noise_step(nstate)
				lp = lerpf(lp, _noise_float(nstate), 0.25)
				samples[i] = (_tri(ph) * 0.50 + _saw(ph) * 0.22 + lp * 0.35) * _env_ad(t, dur, 0.005) * 0.58
		Cue.DIG_IN:
			var dur: float = 0.11
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var lp: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				nstate = _noise_step(nstate)
				lp = lerpf(lp, _noise_float(nstate), 0.14)
				samples[i] = lp * _env_ad(t, dur, 0.010) * 0.55
		Cue.FROST_WAVE:
			var dur: float = 0.18
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			var mph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(980.0, 320.0, pow(u, 0.65))
				ph += TAU * freq / float(sr)
				mph += TAU * (freq * 1.5) / float(sr)
				var fm: float = sin(ph + sin(mph) * 1.4 * (1.0 - u))
				samples[i] = (fm * 0.68 + sin(ph * 2.0) * 0.24) * _env_ad(t, dur, 0.004) * 0.52
		Cue.STOMP:
			var dur: float = 0.10
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(250.0, 72.0, pow(u, 0.55))
				ph += TAU * freq / float(sr)
				samples[i] = (_tri(ph) * 0.65 + _sq(ph) * 0.35) * _env_ad(t, dur, 0.003) * 0.68
		Cue.SHELL_KICK:
			var dur: float = 0.12
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(360.0, 185.0, u)
				ph += TAU * freq / float(sr)
				nstate = _noise_step(nstate)
				var snap: float = _noise_float(nstate) * maxf(0.0, 1.0 - t / 0.022)
				samples[i] = (sin(ph) * 0.65 + _tri(ph * 1.5) * 0.25 + snap * 0.55) * _env_ad(t, dur, 0.002) * 0.62
		Cue.ARMOR_DEFLECT:
			var dur: float = 0.14
			var n: int = int(dur * float(sr))
			samples.resize(n)
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var w: float = sin(TAU * 1180.0 * t) * 0.55 + sin(TAU * 1740.0 * t) * 0.45
				samples[i] = w * _env_ad(t, dur, 0.002) * 0.50
		Cue.BOSS_STUN:
			var dur: float = 0.34
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(118.0, 42.0, pow(u, 0.6))
				ph += TAU * freq / float(sr)
				var thud: float = (sin(ph) * 0.72 + _tri(ph) * 0.28) * _env_ad(t, 0.22, 0.004)
				var chime: float = sin(TAU * (520.0 + sin(t * 28.0) * 35.0) * t) * 0.24 * _env_ad(t, dur, 0.04)
				samples[i] = (thud * 0.78 + chime) * 0.75
		Cue.BOSS_DEFEAT:
			var dur: float = 0.85
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / 0.42
				if u < 1.0:
					var rf: float = lerpf(180.0, 52.0, u)
					ph += TAU * rf / float(sr)
					samples[i] += (_saw(ph) * 0.45 + sin(ph) * 0.55) * _env_ad(t, 0.42, 0.01) * 0.55
			var chord: PackedFloat32Array = _synth_notes([261.63, 329.63, 392.0, 523.25], 0.13, sr, 0.42, true)
			var off: int = int(0.24 * float(sr))
			for j: int in range(chord.size()):
				if off + j < n:
					samples[off + j] += chord[j]
		Cue.BLOCK_BREAK:
			var dur: float = 0.16
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var lp: float = 0.0
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				nstate = _noise_step(nstate)
				lp = lerpf(lp, _noise_float(nstate), 0.32)
				var cf: float = lerpf(420.0, 110.0, u)
				ph += TAU * cf / float(sr)
				samples[i] = (lp * 0.65 + _sq(ph) * 0.25) * _env_ad(t, dur, 0.002) * 0.60
		Cue.POWERUP:
			samples = _synth_notes([523.25, 659.25, 783.99, 1046.50], 0.075, sr, 0.45, true)
		Cue.HURT:
			var dur: float = 0.22
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(265.0, 92.0, pow(u, 0.8))
				ph += TAU * freq / float(sr)
				samples[i] = (_saw(ph) * 0.55 + _sq(ph * 0.5) * 0.30) * _env_ad(t, dur, 0.004) * 0.55
		Cue.LIFE_LOST:
			samples = _synth_notes([392.00, 311.13, 261.63, 196.00], 0.135, sr, 0.48, true)
		Cue.CAVE_WARP:
			var dur: float = 0.28
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var u: float = t / dur
				var freq: float = lerpf(480.0, 125.0, pow(u, 0.7))
				ph += TAU * freq / float(sr)
				var pulse: float = 0.65 + 0.35 * sin(TAU * 7.0 * t)
				samples[i] = (sin(ph) * 0.7 + _tri(ph * 0.5) * 0.3) * pulse * _env_ad(t, dur, 0.01) * 0.52
		Cue.GOAL_CLEAR:
			samples = _synth_notes([523.25, 659.25, 783.99, 880.00, 1046.50], 0.145, sr, 0.46, false)
		Cue.MAP_STEP:
			var dur: float = 0.055
			var n: int = int(dur * float(sr))
			samples.resize(n)
			var ph: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var freq: float = lerpf(540.0, 360.0, t / dur)
				ph += TAU * freq / float(sr)
				samples[i] = _tri(ph) * _env_ad(t, dur, 0.003) * 0.42
		Cue.UI_CONFIRM:
			samples = _synth_notes([659.25, 880.00], 0.045, sr, 0.40, false)

	return _make_wav(samples, sr, false)


static func _quantize_loop_freq(freq: float, loop_sec: float) -> float:
	return maxf(1.0, roundf(freq * loop_sec)) / loop_sec


static func build_bgm_wav(track: Track) -> AudioStreamWAV:
	var sr: int = BGM_MIX_RATE
	var loop_sec: float = 8.0
	if track == Track.BOSS:
		loop_sec = 6.85714285 # 4 bars at 140 BPM
	var n: int = int(roundf(loop_sec * float(sr)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)

	match track:
		Track.OVERWORLD:
			# Warm Nordic harp-like pentatonic pulse + gentle pad (D minor / F major folk feel)
			var melody: Array[float] = [
				293.66, 349.23, 440.00, 523.25, 440.00, 392.00, 349.23, 329.63,
				293.66, 349.23, 440.00, 587.33, 523.25, 440.00, 392.00, 349.23,
			]
			var bass_f1: float = _quantize_loop_freq(146.83, loop_sec)
			var bass_f2: float = _quantize_loop_freq(220.00, loop_sec)
			var step_sec: float = loop_sec / float(melody.size())
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var pad: float = (sin(TAU * bass_f1 * t) * 0.14 + sin(TAU * bass_f2 * t) * 0.08) * (0.85 + 0.15 * sin(TAU * 0.5 * t))
				var step_idx: int = mini(melody.size() - 1, int(floorf(t / step_sec)))
				var lt: float = t - float(step_idx) * step_sec
				var mf: float = melody[step_idx]
				var menv: float = _env_ad(lt, step_sec, 0.012)
				var pluck: float = (sin(TAU * mf * t) * 0.65 + _tri(TAU * mf * t) * 0.35) * menv * 0.22
				samples[i] = pad + pluck
		Track.TRAIL:
			# Brisk rhythmic trail adventure motif + soft Arctic breeze
			var lead: Array[float] = [
				329.63, 392.00, 493.88, 392.00, 440.00, 392.00, 329.63, 293.66,
				329.63, 392.00, 493.88, 587.33, 523.25, 493.88, 440.00, 392.00,
				349.23, 440.00, 523.25, 440.00, 392.00, 329.63, 293.66, 261.63,
				293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66, 246.94,
			]
			var bass: Array[float] = [164.81, 164.81, 130.81, 146.83, 174.61, 146.83, 130.81, 146.83]
			var step_sec: float = loop_sec / float(lead.size())
			var bass_sec: float = loop_sec / float(bass.size())
			var nstate: int = 4242
			var lp: float = 0.0
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var li: int = mini(lead.size() - 1, int(floorf(t / step_sec)))
				var lt: float = t - float(li) * step_sec
				var lf: float = lead[li]
				var bi: int = mini(bass.size() - 1, int(floorf(t / bass_sec)))
				var bt: float = t - float(bi) * bass_sec
				var bf: float = bass[bi]
				nstate = _noise_step(nstate)
				lp = lerpf(lp, _noise_float(nstate), 0.05)
				var lwave: float = (_tri(TAU * lf * t) * 0.60 + sin(TAU * lf * t) * 0.40) * _env_ad(lt, step_sec, 0.008) * 0.22
				var bwave: float = (sin(TAU * bf * t) * 0.75 + _tri(TAU * bf * t) * 0.25) * _env_ad(bt, bass_sec, 0.015) * 0.20
				samples[i] = lwave + bwave + lp * 0.05
		Track.CAVERN:
			# Deep subterranean crystalline drone + slow water-drop echoes
			var f1: float = _quantize_loop_freq(110.0, loop_sec)
			var f2: float = _quantize_loop_freq(164.81, loop_sec)
			var drops: Array[float] = [659.25, 0.0, 523.25, 0.0, 783.99, 0.0, 587.33, 0.0]
			var dstep: float = loop_sec / float(drops.size())
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var drone: float = (sin(TAU * f1 * t) * 0.16 + sin(TAU * f2 * t) * 0.09) * (0.8 + 0.2 * sin(TAU * 0.25 * t))
				var di: int = mini(drops.size() - 1, int(floorf(t / dstep)))
				var dt: float = t - float(di) * dstep
				var df: float = drops[di]
				var chime: float = 0.0
				if df > 0.0 and dt < 0.45:
					chime = sin(TAU * df * t) * _env_ad(dt, 0.45, 0.006) * 0.16
				samples[i] = drone + chime
		Track.BOSS:
			# Driving 140 BPM glacial boss ostinato (D minor tension)
			var bass_line: Array[float] = [
				146.83, 146.83, 174.61, 146.83, 164.81, 146.83, 130.81, 146.83,
				146.83, 146.83, 196.00, 174.61, 164.81, 146.83, 130.81, 110.00,
				146.83, 146.83, 174.61, 146.83, 220.00, 196.00, 174.61, 164.81,
				174.61, 164.81, 146.83, 130.81, 146.83, 130.81, 110.00, 130.81,
			]
			var step_sec: float = loop_sec / float(bass_line.size())
			for i: int in range(n):
				var t: float = float(i) / float(sr)
				var bi: int = mini(bass_line.size() - 1, int(floorf(t / step_sec)))
				var bt: float = t - float(bi) * step_sec
				var bf: float = bass_line[bi]
				var ost: float = (_saw(TAU * bf * t) * 0.35 + _tri(TAU * bf * t) * 0.45 + sin(TAU * bf * 0.5 * t) * 0.20) * _env_ad(bt, step_sec, 0.005) * 0.28
				var stab: float = 0.0
				if (bi % 4) == 0 and bt < 0.14:
					stab = (sin(TAU * bf * 2.0 * t) * 0.5 + _sq(TAU * bf * 3.0 * t) * 0.18) * _env_ad(bt, 0.14, 0.004) * 0.18
				samples[i] = ost + stab

	# Micro crossfade at loop endpoints (10ms) to guarantee zero click on wrap
	var fade_n: int = mini(160, n / 16)
	for k: int in range(fade_n):
		var a: float = float(k) / float(fade_n)
		samples[k] *= a
		samples[n - 1 - k] *= a

	return _make_wav(samples, sr, true)
