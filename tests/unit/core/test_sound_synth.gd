extends GutTest
## #64 : les sons du village existent, sont doux, et aucun n'est un son d'échec agressif.

const MAX_SFX_SECONDS: float = 1.5
const MAX_RINGING_SECONDS: float = 6.0
const RINGING: Array[StringName] = [&"crank", &"mill_bell", &"far_bell"]


func _seconds(stream: AudioStreamWAV) -> float:
	return float(stream.data.size() / 2) / stream.mix_rate


func _peak(stream: AudioStreamWAV) -> float:
	var top: int = 0
	for i: int in range(0, stream.data.size(), 2):
		top = maxi(top, absi(stream.data.decode_s16(i)))
	return top / 32767.0


## Passages par zéro entre `from_s` et `to_s` : mesure la hauteur du son (2 par période).
func _crossings(stream: AudioStreamWAV, from_s: float, to_s: float) -> int:
	var count: int = 0
	var previous: int = 0
	for i: int in range(int(from_s * stream.mix_rate), int(to_s * stream.mix_rate)):
		var v: int = stream.data.decode_s16(i * 2)
		if previous < 0 and v >= 0:
			count += 1
		previous = v
	return count


func test_every_effect_is_a_short_audible_sound() -> void:
	for sound: StringName in SoundSynth.SFX:
		var stream: AudioStreamWAV = SoundSynth.sfx(sound)
		assert_not_null(stream, "l'effet %s existe" % sound)
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_gt(_seconds(stream), 0.05, "%s n'est pas vide" % sound)
		assert_lt(_seconds(stream), MAX_RINGING_SECONDS if sound in RINGING else MAX_SFX_SECONDS, "%s reste court" % sound)
		assert_gt(_peak(stream), 0.2, "%s s'entend" % sound)
		assert_lt(_peak(stream), 0.95, "%s ne sature pas" % sound)
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "un effet ne boucle pas")


func test_the_needed_effects_are_all_there() -> void:
	for sound: StringName in [&"step", &"pickup", &"delivered", &"right", &"wrong", &"bell"]:
		assert_true(SoundSynth.SFX.has(sound), "effet « %s »" % sound)
	assert_null(SoundSynth.sfx(&"inconnu"))


func test_the_wrong_answer_is_a_soft_rising_boing_never_harsh() -> void:
	var wrong: AudioStreamWAV = SoundSynth.sfx(&"wrong")
	var right: AudioStreamWAV = SoundSynth.sfx(&"right")
	assert_lt(_peak(wrong), _peak(right), "plus doux que la bonne réponse")
	assert_lt(_peak(wrong), 0.6, "jamais fort")
	var start: int = _crossings(wrong, 0.02, 0.07)
	var end: int = _crossings(wrong, 0.25, 0.30)
	assert_gt(start, 12, "pas de note grave : plus de 250 Hz au début (12 périodes en 0,05 s)")
	assert_gt(end, start, "la hauteur monte comme une question, elle ne s'effondre pas")


func test_ambiences_loop_without_a_seam() -> void:
	for sound: StringName in SoundSynth.AMBIENCES:
		var stream: AudioStreamWAV = SoundSynth.ambience(sound)
		assert_not_null(stream, "l'ambiance %s existe" % sound)
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s tourne en boucle" % sound)
		assert_eq(stream.loop_end, stream.data.size() / 2, "la boucle couvre tout le son")
		assert_gt(_seconds(stream), 5.0, "%s : assez long pour ne pas lasser" % sound)
		assert_lt(_peak(stream), 0.7, "%s reste en fond" % sound)
	assert_null(SoundSynth.ambience(&"inconnu"))


func test_the_music_is_gentle_and_loops() -> void:
	var music: AudioStreamWAV = SoundSynth.music()
	assert_eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_almost_eq(_seconds(music), SoundSynth.MUSIC_SECONDS, 0.01)
	assert_gt(_peak(music), 0.2, "elle s'entend")
	assert_lt(_peak(music), 0.6, "mais reste douce")


func test_sounds_are_the_same_every_time() -> void:
	assert_eq(SoundSynth.sfx(&"step").data, SoundSynth.sfx(&"step").data)
	assert_eq(SoundSynth.ambience(&"birds").data, SoundSynth.ambience(&"birds").data)
	assert_eq(SoundSynth.music(4.0).data, SoundSynth.music(4.0).data)


## La fermeture du jeu (ou d une scène seule, pour la capture) ne doit pas attendre la musique.
func test_cancelled_music_stops_early_and_is_quiet_after_reset() -> void:
	SoundSynth.cancelled = true
	var cut: AudioStreamWAV = SoundSynth.music()
	SoundSynth.cancelled = false
	assert_lt(_peak(cut), 0.01, "annulée avant la première note : rien n est fabriqué")
	assert_gt(_peak(SoundSynth.music(4.0)), 0.1, "la fabrication normale reprend après la remise à faux")
