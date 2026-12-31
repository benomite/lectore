class_name Sounds
extends Node
## Des sons calcules, sans fichier : la riviere, l'eau qui coule, le bois qu'on pose, une note par fleur.

const RATE: int = 22050
const NOTES: Array[float] = [261.6, 293.7, 329.6, 392.0, 440.0, 523.3, 587.3, 659.3]

var _river: AudioStreamPlayer
var _trickle: AudioStreamPlayer
var _plucks: Array[AudioStreamWAV] = []
var _knock: AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	_river = _loop(_noise(3.0, 0.035), -24.0)
	_trickle = _loop(_noise(2.0, 0.3), -60.0)
	for note: float in NOTES:
		_plucks.append(_tone(note, 1.4, 4.0))
	_knock = _tone(170.0, 0.16, 32.0)
	for i: int in 8:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func listen(from_the_river: float, flowing: float, delta: float) -> void:
	_river.volume_db = lerpf(_river.volume_db, -22.0 - clampf(from_the_river, 0.0, 25.0) * 0.8, minf(1.0, delta * 3.0))
	_trickle.volume_db = lerpf(_trickle.volume_db, -60.0 if flowing < 0.01 else -33.0 + minf(flowing, 3.0) * 2.0, minf(1.0, delta * 3.0))


func flower(index: int) -> void:
	_play(_plucks[(index * 5 + index / 7) % _plucks.size()], -17.0, 1.0)


func knock(pitch: float = 1.0) -> void:
	_play(_knock, -9.0, pitch)


func _play(sound: AudioStream, volume: float, pitch: float) -> void:
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = sound
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.play()


func _loop(sound: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = sound
	player.volume_db = volume
	add_child(player)
	player.play()
	return player


static func _noise(seconds: float, softness: float) -> AudioStreamWAV:
	var count: int = int(seconds * RATE)
	var fade: int = RATE / 4
	var raw: PackedFloat32Array = []
	raw.resize(count + fade)
	var last: float = 0.0
	var loudest: float = 0.001
	for i: int in raw.size():
		last = lerpf(last, randf_range(-1.0, 1.0), softness)
		raw[i] = last
		loudest = maxf(loudest, absf(last))
	var mixed: PackedFloat32Array = raw.slice(0, count)
	for i: int in fade:
		mixed[i] = raw[i] * i / fade + raw[count + i] * (fade - i) / fade
	return _wav(mixed, 0.9 / loudest, true)


static func _tone(pitch: float, seconds: float, damping: float) -> AudioStreamWAV:
	var raw: PackedFloat32Array = []
	raw.resize(int(seconds * RATE))
	for i: int in raw.size():
		var t: float = float(i) / RATE
		raw[i] = (sin(TAU * pitch * t) + 0.35 * sin(TAU * pitch * 2.0 * t) * exp(-t * 6.0)) * exp(-t * damping) * minf(1.0, t * 250.0) * minf(1.0, (seconds - t) * 20.0)
	return _wav(raw, 0.6, false)


static func _wav(raw: PackedFloat32Array, gain: float, looped: bool) -> AudioStreamWAV:
	var bytes: PackedByteArray = []
	bytes.resize(raw.size() * 2)
	for i: int in raw.size():
		bytes.encode_s16(i * 2, int(clampf(raw[i] * gain, -1.0, 1.0) * 32000.0))
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	if looped:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = raw.size()
	return sound
