class_name SoundSynth
extends RefCounted
## Les sons du village, synthétisés par le code (docs/07 « Sons et musique ») : aucun fichier
## audio à suivre dans le dépôt, et rien à importer. Tout est déterministe (graines fixes).
## Sortie : `AudioStreamWAV` mono 16 bits à `RATE` Hz.
##
## Invariant n°1 : aucun son d'échec agressif. `wrong` est un petit « boing » rigolo, doux,
## qui monte comme une question ; jamais de buzzer ni de note grave.

const RATE: int = 22050
## Gamme pentatonique de do : toutes les notes vont ensemble.
const NOTES: Dictionary = {
	"C3": 130.81, "F3": 174.61, "G3": 196.00, "A3": 220.00,
	"C4": 261.63, "E4": 329.63, "A4": 440.00,
	"C5": 523.25, "D5": 587.33, "E5": 659.25, "G5": 783.99, "A5": 880.00,
}
## Les effets, leur nom est celui de `Sound.play_sfx`.
const SFX: Array[StringName] = [&"step", &"pickup", &"delivered", &"right", &"wrong", &"bell", &"purr", &"splash", &"quack", &"bell_post", &"stroke", &"rustle", &"knock", &"cluck", &"croak", &"page", &"crank", &"mill_bell", &"far_bell", &"door", &"plop"]
## Les ambiances en boucle.
const AMBIENCES: Array[StringName] = [&"river", &"birds", &"wheel"]
## Le ronron dure `PURR_SECONDS` et vibre à `PURR_RUMBLE_HZ`.
const PURR_SECONDS: float = 1.1
const PURR_RUMBLE_HZ: float = 26.0
## Durée de la musique du village (8 mesures à 60 battements par minute).
const MUSIC_SECONDS: float = 32.0

## Durée de l'air de fête (8 mesures de 4 temps à 100 battements par minute).
const PARTY_SECONDS: float = 19.2

## Levé par `Sound` quand le jeu se ferme pendant la fabrication : les boucles lourdes s'arrêtent
## à la note suivante (un résultat incomplet est alors jeté), et la fermeture n'attend pas.
static var cancelled: bool = false


## Un effet par son nom ; `null` si le nom est inconnu.
static func sfx(sound: StringName) -> AudioStreamWAV:
	match sound:
		&"step":
			return _stream(_step(), false)
		&"pickup":
			return _stream(_pickup(), false)
		&"delivered":
			return _stream(_delivered(), false)
		&"right":
			return _stream(_right(), false)
		&"wrong":
			return _stream(_wrong(), false)
		&"bell":
			return _stream(_bell(), false)
		&"purr":
			return _stream(_purr(), false)
		&"splash":
			return _stream(_splash(), false)
		&"quack":
			return _stream(_quack(), false)
		&"bell_post":
			return _stream(_bell_post(), false)
		&"stroke":
			return _stream(_stroke(), false)
		&"rustle":
			return _stream(_rustle(), false)
		&"knock":
			return _stream(_knock(), false)
		&"cluck":
			return _stream(_cluck(), false)
		&"croak":
			return _stream(_croak(), false)
		&"page":
			return _stream(_page(), false)
		&"crank":
			return _stream(_crank(), false)
		&"mill_bell":
			return _stream(_mill_bell(), false)
		&"far_bell":
			return _stream(_far_bell(), false)
		&"door":
			return _stream(_door(), false)
		&"plop":
			return _stream(_plop(), false)
	return null


## Une ambiance en boucle par son nom ; `null` si le nom est inconnu.
static func ambience(sound: StringName) -> AudioStreamWAV:
	match sound:
		&"river":
			return _stream(_river(), true)
		&"birds":
			return _stream(_birds(), true)
		&"wheel":
			return _stream(_wheel(), true)
	return null


## La musique douce du village et de l'écran titre, en boucle. `seconds` < `MUSIC_SECONDS` donne
## un extrait (les tests).
static func music(seconds: float = MUSIC_SECONDS) -> AudioStreamWAV:
	return _stream(_music(seconds), true)


## L'air de fête du village, en boucle : plus vif que la musique douce, toujours sur la même gamme.
static func party_music(seconds: float = PARTY_SECONDS) -> AudioStreamWAV:
	return _stream(_party_music(seconds), true)


# --- Assemblage ---


static func _stream(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func _silence(duration: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(duration * RATE))
	return out


static func _mix(track: PackedFloat32Array, start: float, sound: PackedFloat32Array, gain: float) -> void:
	var offset: int = int(start * RATE)
	for i: int in sound.size():
		if offset + i >= track.size():
			return
		track[offset + i] += sound[i] * gain


## Note de boîte à musique : sinus et octave, attaque courte, extinction douce.
static func _pluck(freq: float, duration: float, decay: float = 5.0) -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(duration)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.01) * exp(-t * decay)
		out[i] = env * (sin(TAU * freq * t) + 0.3 * sin(TAU * 2.0 * freq * t))
	return out


## Nappe douce (deux sinus à peine désaccordés), qui entre et sort en fondu.
static func _pad(freq: float, duration: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(duration)
	var fade: float = minf(0.8, duration / 3.0) * RATE
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, minf(i / fade, (out.size() - i) / fade))
		out[i] = env * 0.5 * (sin(TAU * freq * t) + sin(TAU * freq * 1.003 * t))
	return out


static func _fade_edges(samples: PackedFloat32Array, seconds: float = 0.008) -> PackedFloat32Array:
	var k: int = mini(int(seconds * RATE), int(samples.size() * 0.5))
	for i: int in k:
		var w: float = float(i) / k
		samples[i] *= w
		samples[samples.size() - 1 - i] *= w
	return samples


static func _normalize(samples: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var top: float = 0.0
	for v: float in samples:
		top = maxf(top, absf(v))
	if top > 0.0:
		for i: int in samples.size():
			samples[i] *= peak / top
	return samples


static func _lowpass(samples: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var acc: float = 0.0
	for i: int in samples.size():
		acc += k * (samples[i] - acc)
		samples[i] = acc
	return samples


static func _noise(duration: float, seed_value: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: PackedFloat32Array = _silence(duration)
	for i: int in out.size():
		out[i] = rng.randf_range(-1.0, 1.0)
	return out


## Fond la fin dans le début : la boucle n'a pas de couture.
static func _crossfade_loop(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var k: int = int(seconds * RATE)
	var body: PackedFloat32Array = samples.slice(0, samples.size() - k)
	for i: int in k:
		var w: float = float(i) / k
		body[i] = body[i] * w + samples[samples.size() - k + i] * (1.0 - w)
	return body


# --- Musique ---


static func _music(seconds: float) -> PackedFloat32Array:
	var beat: float = 1.0
	var bar: float = 4.0 * beat
	# Do – la mineur – fa – sol : doux, sans tension.
	var chords: Array = [["C3", "E4", "C5"], ["A3", "C4", "E5"], ["F3", "A4", "C5"], ["G3", "D5", "G5"]]
	# Par mesure : [temps, note, durée en temps].
	var melody: Array = [
		[[0.0, "E5", 1.5], [2.0, "D5", 0.5], [3.0, "C5", 1.0]],
		[[0.0, "C5", 1.0], [1.5, "E5", 1.0], [3.0, "G5", 1.0]],
		[[0.0, "A5", 1.5], [2.0, "G5", 1.0], [3.0, "E5", 1.0]],
		[[0.0, "D5", 2.0], [3.0, "E5", 1.0]],
		[[0.0, "G5", 1.0], [1.0, "E5", 1.0], [2.0, "D5", 1.0], [3.0, "C5", 1.0]],
		[[0.0, "E5", 2.0], [2.5, "G5", 1.5]],
		[[0.0, "A5", 1.0], [1.0, "G5", 1.0], [2.0, "E5", 1.0], [3.0, "D5", 1.0]],
		[[0.0, "C5", 3.0]],
	]
	var track: PackedFloat32Array = _silence(seconds)
	for b: int in 8:
		var start: float = b * bar
		if start >= seconds:
			break
		if cancelled:
			break
		for note: String in chords[b % 4]:
			_mix(track, start, _pad(NOTES[note], bar + 0.4), 0.16)
		for hit: Array in melody[b]:
			if cancelled:
				break
			_mix(track, start + float(hit[0]) * beat, _pluck(NOTES[hit[1]], float(hit[2]) * beat + 0.6), 0.28)
	return _normalize(_fade_edges(track, 0.006), 0.5)


static func _party_music(seconds: float) -> PackedFloat32Array:
	var beat: float = 0.6
	var bar: float = 4.0 * beat
	# Do – sol – la mineur – fa, deux fois : une ronde joyeuse qui retombe toujours sur ses pieds.
	var chords: Array = [["C3", "E4", "C5"], ["G3", "D5", "G5"], ["A3", "C4", "E5"], ["F3", "A4", "C5"]]
	# Par mesure : [temps, note, durée en temps].
	var melody: Array = [
		[[0.0, "C5", 0.5], [0.5, "E5", 0.5], [1.0, "G5", 1.0], [2.0, "E5", 0.5], [2.5, "G5", 0.5], [3.0, "A5", 1.0]],
		[[0.0, "G5", 1.0], [1.0, "E5", 0.5], [1.5, "D5", 0.5], [2.0, "E5", 1.0], [3.0, "D5", 1.0]],
		[[0.0, "E5", 0.5], [0.5, "A5", 0.5], [1.0, "G5", 1.0], [2.0, "E5", 0.5], [2.5, "C5", 0.5], [3.0, "D5", 1.0]],
		[[0.0, "C5", 1.0], [1.0, "E5", 1.0], [2.0, "G5", 2.0]],
		[[0.0, "G5", 0.5], [0.5, "A5", 0.5], [1.0, "G5", 1.0], [2.0, "E5", 0.5], [2.5, "G5", 0.5], [3.0, "A5", 1.0]],
		[[0.0, "G5", 1.0], [1.0, "E5", 1.0], [2.0, "D5", 1.0], [3.0, "E5", 1.0]],
		[[0.0, "A5", 0.5], [0.5, "G5", 0.5], [1.0, "E5", 1.0], [2.0, "C5", 0.5], [2.5, "D5", 0.5], [3.0, "E5", 1.0]],
		[[0.0, "C5", 1.0], [1.0, "G5", 1.0], [2.0, "C5", 2.0]],
	]
	var track: PackedFloat32Array = _silence(seconds)
	for b: int in 8:
		var start: float = b * bar
		if start >= seconds or cancelled:
			break
		var chord: Array = chords[b % 4]
		for note: String in chord:
			_mix(track, start, _pad(NOTES[note], bar + 0.3), 0.12)
		# Un petit « oum-pa » : la basse au premier et au troisième temps, l'accord aux autres.
		for step: int in 4:
			var tone: String = chord[0] if step % 2 == 0 else chord[1]
			_mix(track, start + step * beat, _pluck(NOTES[tone], 0.35, 9.0), 0.2)
		for hit: Array in melody[b]:
			if cancelled:
				break
			_mix(track, start + float(hit[0]) * beat, _pluck(NOTES[hit[1]], float(hit[2]) * beat + 0.4, 6.0), 0.3)
	return _normalize(_fade_edges(track, 0.006), 0.5)


# --- Ambiances ---


static func _river() -> PackedFloat32Array:
	var duration: float = 8.0
	var base: PackedFloat32Array = _lowpass(_noise(duration, 7), 0.12)
	for i: int in base.size():
		var t: float = float(i) / RATE
		# Le clapotis respire ; périodes entières sur la durée.
		base[i] *= 0.75 + 0.25 * sin(TAU * t / duration * 2.0) + 0.1 * sin(TAU * t / duration * 5.0)
	return _crossfade_loop(_normalize(base, 0.6), 0.5)


static func _chirp(f0: float, f1: float, duration: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(duration)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / out.size()
		phase += TAU * lerpf(f0, f1, t) / RATE
		out[i] = pow(sin(PI * t), 1.5) * sin(phase)
	return out


static func _birds() -> PackedFloat32Array:
	var track: PackedFloat32Array = _silence(12.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for bird: Array in [[0.8, 3200.0], [2.9, 2600.0], [3.3, 2900.0], [5.6, 3500.0], [8.2, 2700.0], [9.9, 3100.0]]:
		var when: float = bird[0]
		for _i: int in rng.randi_range(2, 4):
			var up: bool = rng.randf() < 0.5
			var f: float = bird[1]
			_mix(track, when, _chirp(f * (0.85 if up else 1.1), f * (1.15 if up else 0.9), 0.09), 0.5)
			when += 0.13
	# Un souffle très léger de feuillage.
	_mix(track, 0.0, _lowpass(_noise(12.0, 3), 0.05), 0.25)
	return _normalize(_fade_edges(track, 0.02), 0.6)


# --- Effets ---


static func _step() -> PackedFloat32Array:
	var out: PackedFloat32Array = _noise(0.12, 5)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] = exp(-t * 45.0) * (sin(TAU * 110.0 * t) * 0.6 + out[i] * 0.35)
	return _normalize(_fade_edges(_lowpass(out, 0.35)), 0.5)


## La sonnette du vélo : deux « dring » clairs, avec leur harmonique qui tinte.
static func _bell() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.7)
	for ring: int in 2:
		_mix(out, 0.17 * ring, _pluck(NOTES["A5"], 0.35, 7.0), 0.6)
		_mix(out, 0.17 * ring, _pluck(NOTES["A5"] * 2.76, 0.25, 12.0), 0.25)
	return _normalize(_fade_edges(out), 0.6)


static func _pickup() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.4)
	_mix(out, 0.0, _pluck(NOTES["C4"] * 1.5, 0.2, 9.0), 0.6)
	_mix(out, 0.09, _pluck(NOTES["C5"], 0.3, 8.0), 0.6)
	return _normalize(_fade_edges(out), 0.6)


static func _delivered() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.8)
	for i: int in 3:
		_mix(out, 0.1 * i, _pluck(NOTES[["C5", "E5", "G5"][i]], 0.5, 6.0), 0.5)
	_mix(out, 0.32, _pluck(NOTES["C5"] * 2.0, 0.45, 6.0), 0.25)
	return _normalize(_fade_edges(out), 0.65)


## Bonne réponse : une petite montée joyeuse.
static func _right() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.9)
	_mix(out, 0.00, _pluck(NOTES["C5"], 0.4, 6.0), 0.5)
	_mix(out, 0.10, _pluck(NOTES["E5"], 0.4, 6.0), 0.5)
	_mix(out, 0.20, _pluck(NOTES["G5"], 0.5, 6.0), 0.5)
	_mix(out, 0.32, _pluck(NOTES["A5"], 0.6, 5.0), 0.55)
	_mix(out, 0.32, _pluck(NOTES["C5"] * 2.0, 0.6, 5.0), 0.3)
	return _normalize(_fade_edges(out), 0.7)


## Mauvaise réponse : un « boing » comique, doux, qui monte comme une question.
static func _wrong() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.5)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / out.size()
		var wobble: float = 1.0 + 0.04 * sin(TAU * 9.0 * t)
		var rise: float = pow(sin(PI * minf(1.0, t * 1.4) / 2.0), 2.0)
		phase += TAU * (330.0 + 190.0 * rise) * wobble / RATE
		var env: float = minf(1.0, i / (0.02 * RATE)) * exp(-t * 4.0)
		out[i] = env * (sin(phase) + 0.2 * sin(2.0 * phase))
	return _normalize(_fade_edges(out), 0.5)


## Le ronron de Pompon : un souffle grave et doux, haché vingt-six fois par seconde, qui enfle et retombe.
static func _purr() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(PURR_SECONDS)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var hum: float = sin(TAU * 110.0 * t) + 0.6 * sin(TAU * 220.0 * t) + 0.4 * sin(TAU * 330.0 * t)
		var rumble: float = 0.55 + 0.45 * sin(TAU * PURR_RUMBLE_HZ * t)
		out[i] = sin(PI * t / PURR_SECONDS) * rumble * hum
	return _normalize(_fade_edges(out), 0.35)


## La fontaine qui éclabousse : un souffle d'eau clair qui s'éteint, avec trois gouttes qui tombent.
static func _splash() -> PackedFloat32Array:
	var out: PackedFloat32Array = _noise(0.8, 11)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] *= exp(-t * 5.0) * minf(1.0, t * 60.0)
	out = _lowpass(out, 0.5)
	for drop: int in 3:
		_mix(out, 0.2 + 0.12 * drop, _pluck(NOTES["E5"] * (1.0 + 0.25 * drop), 0.15, 25.0), 0.5)
	return _normalize(_fade_edges(out), 0.5)


## Le « coin-coin » d'un canard : deux notes nasales qui glissent vers le bas.
static func _quack() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.6)
	for quack: int in 2:
		var start: int = int(0.28 * quack * RATE)
		var phase: float = 0.0
		for i: int in int(0.2 * RATE):
			var t: float = float(i) / (0.2 * RATE)
			phase += TAU * (520.0 - 160.0 * t) / RATE
			out[start + i] += sin(phase) * 0.6 * (sin(3.0 * phase) * 0.3 + 0.7) * sin(PI * t)
	return _normalize(_fade_edges(out), 0.45)


## La cloche du village : un « ding dong » grave, deux notes rondes qui résonnent.
static func _bell_post() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(1.3)
	_mix(out, 0.0, _pluck(NOTES["G3"], 0.9, 3.5), 0.7)
	_mix(out, 0.0, _pluck(NOTES["G3"] * 2.4, 0.6, 6.0), 0.3)
	_mix(out, 0.45, _pluck(NOTES["C3"], 0.85, 3.5), 0.7)
	_mix(out, 0.45, _pluck(NOTES["C3"] * 2.4, 0.55, 6.0), 0.3)
	return _normalize(_fade_edges(out), 0.6)


static func _stroke() -> PackedFloat32Array:
	return _normalize(_fade_edges(_lowpass(_swell(0.45, 23), 0.3)), 0.24)


static func _rustle() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.9)
	for gust: int in 3:
		_mix(out, 0.25 * gust, _lowpass(_swell(0.35, 31 + gust), 0.6), 0.8 - 0.2 * gust)
	return _normalize(_fade_edges(out), 0.3)


static func _knock() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.8)
	for blow: int in 3:
		_mix(out, 0.2 * blow, _pluck(180.0, 0.14, 30.0), 0.8)
		_mix(out, 0.2 * blow, _pluck(310.0, 0.08, 45.0), 0.4)
	return _normalize(_fade_edges(out), 0.55)


static func _cluck() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.75)
	for call: int in 3:
		var last: bool = call == 2
		_mix(out, 0.19 * call, _glide(620.0, 980.0 if last else 480.0, 0.26 if last else 0.09), 0.8)
	return _normalize(_fade_edges(out), 0.4)


static func _croak() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.7)
	for call: int in 2:
		var throat: PackedFloat32Array = _glide(170.0, 260.0, 0.28)
		for i: int in throat.size():
			throat[i] *= 0.5 + 0.5 * sin(TAU * 38.0 * float(i) / RATE)
		_mix(out, 0.33 * call, throat, 0.8)
	return _normalize(_fade_edges(out), 0.45)


static func _page() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.4)
	_mix(out, 0.0, _lowpass(_swell(0.3, 51), 0.7), 0.6)
	_mix(out, 0.17, _lowpass(_swell(0.18, 52), 0.8), 0.4)
	return _normalize(_fade_edges(out), 0.22)


static func _crank() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(2.4)
	for tooth: int in 12:
		_mix(out, 0.19 * tooth, _pluck(240.0 + 25.0 * (tooth % 3), 0.07, 50.0), 0.5)
	for turn: int in 3:
		_mix(out, 0.8 * turn, _glide(310.0, 350.0, 0.6), 0.14)
	return _normalize(_fade_edges(out), 0.4)


static func _door() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(1.3)
	_mix(out, 0.0, _pluck(210.0, 0.12, 40.0), 0.7)
	for groan: int in 5:
		_mix(out, 0.16 + 0.17 * groan, _glide(118.0 + 14.0 * groan, 132.0 + 17.0 * groan, 0.2), 0.16)
	return _normalize(_fade_edges(out), 0.3)


static func _plop() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.4)
	_mix(out, 0.0, _glide(210.0, 620.0, 0.09), 0.6)
	_mix(out, 0.07, _glide(380.0, 760.0, 0.06), 0.3)
	_mix(out, 0.0, _lowpass(_swell(0.35, 31), 0.35), 0.35)
	return _normalize(_fade_edges(out), 0.38)


static func _mill_bell() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(4.0)
	for partial: Array in [[1.0, 1.1, 0.6], [2.0, 1.6, 0.35], [2.76, 2.4, 0.3], [5.4, 4.0, 0.12]]:
		_mix(out, 0.0, _pluck(NOTES["E5"] * 0.5 * float(partial[0]), 3.9, partial[1]), partial[2])
	return _normalize(_fade_edges(out), 0.55)


static func _far_bell() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(5.2)
	for stroke: int in 2:
		_mix(out, 1.2 * stroke, _lowpass(_mill_bell(), 0.12), 0.9)
	return _normalize(_fade_edges(out), 0.24)


static func _wheel() -> PackedFloat32Array:
	var duration: float = 8.4
	var out: PackedFloat32Array = _silence(duration)
	for paddle: int in 24:
		_mix(out, 0.35 * paddle, _lowpass(_swell(0.34, 70 + paddle % 5), 0.25), 0.7)
	var tune: Array[Array] = [[0.4, 220.0, 226.0, 0.9], [1.7, 262.0, 255.0, 0.7], [2.8, 324.0, 318.0, 1.2], [5.0, 262.0, 250.0, 0.8], [6.2, 214.0, 208.0, 1.5]]
	for creak: Array in tune:
		_mix(out, creak[0], _glide(creak[1], creak[2], creak[3]), 0.16)
	return _normalize(_fade_edges(out, 0.02), 0.5)


static func _swell(duration: float, seed_value: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = _noise(duration, seed_value)
	for i: int in out.size():
		out[i] *= pow(sin(PI * float(i) / out.size()), 2.0)
	return out


static func _glide(from_hz: float, to_hz: float, duration: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(duration)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / out.size()
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		out[i] = sin(PI * t) * (sin(phase) + 0.45 * sin(2.0 * phase) + 0.25 * sin(3.0 * phase))
	return out
