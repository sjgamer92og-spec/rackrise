class_name SoundFX
extends Node
## Tiny procedural audio: short synthesised tones and an optional ambient pad.
## No audio files, so the APK stays small.

var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _music: AudioStreamPlayer
const RATE := 22050


func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -22.0
	_music.stream = _make_pad()
	add_child(_music)
	Bus.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if Game.s.is_empty():
		return
	if bool(Game.s.settings.music) and not _music.playing:
		_music.play()
	elif not bool(Game.s.settings.music) and _music.playing:
		_music.stop()


func play(kind: String) -> void:
	if Game.s.is_empty() or not bool(Game.s.settings.sfx):
		return
	var seq: Array = []
	match kind:
		"click": seq = [[720.0, 0.05, 0.25]]
		"good": seq = [[660.0, 0.07, 0.3], [990.0, 0.09, 0.28]]
		"bad": seq = [[200.0, 0.12, 0.35], [150.0, 0.14, 0.3]]
		"warn": seq = [[440.0, 0.09, 0.3], [430.0, 0.09, 0.25]]
		"alarm": seq = [[880.0, 0.08, 0.3], [660.0, 0.08, 0.3], [880.0, 0.08, 0.3]]
		"cash": seq = [[880.0, 0.05, 0.25], [1180.0, 0.05, 0.25], [1480.0, 0.1, 0.22]]
		_: seq = [[600.0, 0.05, 0.2]]
	var stream := _tones(seq)
	var player := _free_player()
	if player == null:
		return
	player.stream = stream
	player.play()


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return _pool[0] if not _pool.is_empty() else null


func _tones(seq: Array) -> AudioStreamWAV:
	var total := 0.0
	for s in seq:
		total += float(s[1])
	var key := str(seq)
	if _cache.has(key):
		return _cache[key]
	var count := int(total * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var idx := 0
	for s in seq:
		var freq: float = s[0]
		var dur: float = s[1]
		var amp: float = s[2]
		var n := int(dur * RATE)
		for i in range(n):
			if idx >= count:
				break
			var env: float = 1.0 - float(i) / float(maxi(1, n))
			env *= env
			var v: float = sin(TAU * freq * float(i) / RATE) * amp * env
			# A touch of higher harmonic makes it feel chippy.
			v += sin(TAU * freq * 2.0 * float(i) / RATE) * amp * 0.2 * env
			data.encode_s16(idx * 2, int(clampf(v, -1.0, 1.0) * 24000.0))
			idx += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	_cache[key] = wav
	return wav


func _make_pad() -> AudioStreamWAV:
	var dur := 8.0
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var freqs := [110.0, 164.8, 220.0, 277.2]
	for i in range(n):
		var t := float(i) / RATE
		var v := 0.0
		for f in freqs:
			v += sin(TAU * f * t) * 0.08
			v += sin(TAU * f * 1.005 * t) * 0.05
		var swell: float = 0.55 + 0.45 * sin(TAU * t / dur)
		# Fade ends so the loop does not click.
		var fade: float = minf(1.0, minf(t, dur - t) * 2.0)
		data.encode_s16(i * 2, int(clampf(v * swell * fade * 0.5, -1.0, 1.0) * 20000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav
