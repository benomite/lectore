extends GutTest
## #64 : musique douce qui baisse pendant la lecture, ambiances, effets, volumes du parent gardés.

const SOUND := preload("res://scripts/core/sound.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var sound: Node
var state: Node
var save_dir: String = ""
var speaking: bool = false


func before_each() -> void:
	speaking = false
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/sound_%d" % Time.get_ticks_usec())
	state = _new_state()
	sound = SOUND.new()
	sound.autoload_assets = false
	sound.game_state = state
	sound.speech_probe = func() -> bool: return speaking
	add_child_autofree(sound)


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _new_state() -> Node:
	var fresh: Node = GAME_STATE.new()
	fresh.save_dir = save_dir
	fresh.progress = autofree(PROGRESS.new())
	add_child_autofree(fresh)  # _ready charge la sauvegarde
	return fresh


func _db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func test_music_comes_with_the_game_on_title_and_village() -> void:
	sound.install_assets({&"music": SoundSynth.music(2.0)})
	assert_true(sound.is_music_playing(), "la musique joue dès que les sons sont prêts, avant tout écran")
	var music: AudioStreamWAV = sound._music.stream
	assert_eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD, "en boucle, d'un écran à l'autre")


func test_music_lowers_by_itself_while_a_word_is_read_aloud() -> void:
	var calm: float = _db(SOUND.BUS_MUSIC)
	speaking = true
	for i: int in 3:
		sound._process(0.1)
	var mid: float = _db(SOUND.BUS_MUSIC)
	assert_lt(mid, calm, "la musique baisse dès que la voix lit")
	for i: int in 20:
		sound._process(0.1)
	assert_lt(_db(SOUND.BUS_MUSIC), mid, "elle baisse doucement, pas d'un coup")
	assert_gt(_db(SOUND.BUS_MUSIC), AudioMix.MUTE_DB, "mais elle ne se coupe pas")
	assert_lt(_db(SOUND.BUS_AMBIENCE), AudioMix.bus_db(sound.sfx_volume * AudioMix.AMBIENCE_LEVEL), "les ambiances aussi")
	speaking = false
	for i: int in 30:
		sound._process(0.1)
	assert_almost_eq(_db(SOUND.BUS_MUSIC), calm, 0.01, "la lecture finie, la musique revient")


func test_ambience_plays_in_the_village_and_stops_when_it_closes() -> void:
	sound.start_ambience()  # demandée avant que les sons soient prêts
	assert_false(sound.is_ambience_playing())
	sound.install_assets({&"river": SoundSynth.ambience(&"river"), &"birds": SoundSynth.ambience(&"birds")})
	assert_true(sound.is_ambience_playing(), "les oiseaux chantent dès que les sons arrivent")
	sound.stop_ambience()
	assert_false(sound.is_ambience_playing())


func test_the_river_is_only_heard_near_the_water() -> void:
	sound.set_river_gain(AudioMix.river_gain(Vector3(VillagePlan.crossing("OldBridge").middle.x, 0, 0)))
	var near: float = sound._river.volume_db
	sound.set_river_gain(AudioMix.river_gain(Vector3(-9, 0, 3)))
	var far: float = sound._river.volume_db
	sound.set_river_gain(AudioMix.river_gain(Vector3(5, 0, 3)))
	assert_almost_eq(near, 0.0, 0.01, "au bord de l'eau, la rivière est pleine")
	assert_lt(far, near, "plus loin, elle s'éloigne")
	assert_eq(sound._river.volume_db, AudioMix.MUTE_DB, "loin de l'eau, on ne l'entend plus")


func test_an_effect_is_played_and_remembered() -> void:
	sound.install_assets({&"right": SoundSynth.sfx(&"right")})
	sound.play_sfx(&"right")
	assert_eq(sound.played, [&"right"] as Array[StringName])
	var playing: int = 0
	for voice: AudioStreamPlayer in sound._voices:
		playing += 1 if voice.playing else 0
	assert_eq(playing, 1, "l'effet sonne")
	sound.play_sfx(&"inconnu")  # sans effet, sans plantage
	assert_eq(sound.played.size(), 2)


func test_effects_can_overlap() -> void:
	sound.install_assets({&"step": SoundSynth.sfx(&"step"), &"right": SoundSynth.sfx(&"right")})
	sound.play_sfx(&"step")
	sound.play_sfx(&"right")
	var playing: int = 0
	for voice: AudioStreamPlayer in sound._voices:
		playing += 1 if voice.playing else 0
	assert_eq(playing, 2, "un pas n'efface pas la bonne réponse")


func test_the_parent_sets_music_and_effects_volumes_and_they_are_kept() -> void:
	sound.set_music_volume(0.2)
	sound.set_sfx_volume(0.4)
	assert_almost_eq(_db(SOUND.BUS_MUSIC), AudioMix.bus_db(0.2), 0.01, "la musique suit son curseur")
	assert_almost_eq(_db(SOUND.BUS_EFFECTS), AudioMix.bus_db(0.4), 0.01, "les effets suivent le leur")
	var relaunch: Node = _new_state()  # « relancement » : la sauvegarde est relue
	assert_almost_eq(relaunch.music_volume, 0.2, 0.001)
	assert_almost_eq(relaunch.sfx_volume, 0.4, 0.001)
	var second: Node = SOUND.new()
	second.autoload_assets = false
	second.game_state = relaunch
	add_child_autofree(second)
	assert_almost_eq(second.music_volume, 0.2, 0.001, "le son relancé reprend les réglages du parent")
	assert_almost_eq(second.sfx_volume, 0.4, 0.001)


func test_music_at_zero_is_silent() -> void:
	sound.set_music_volume(0.0)
	assert_eq(_db(SOUND.BUS_MUSIC), AudioMix.MUTE_DB)


func test_a_gentle_festive_tune_replaces_the_music_during_the_party_then_gives_it_back() -> void:
	var calm: AudioStreamWAV = SoundSynth.music(2.0)
	var festive: AudioStreamWAV = SoundSynth.party_music(2.0)
	assert_eq(festive.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_ne(festive.data, calm.data, "un air à lui")
	sound.install_assets({&"music": calm, &"party": festive})
	assert_false(sound.is_party_music_playing())
	sound.start_party_music()
	assert_true(sound.is_party_music_playing())
	assert_eq(sound._music.stream, festive)
	sound.stop_party_music()
	assert_false(sound.is_party_music_playing())
	assert_true(sound.is_music_playing())
	assert_eq(sound._music.stream, calm)


func test_a_party_asked_before_the_sounds_are_ready_starts_with_them() -> void:
	sound.start_party_music()
	sound.install_assets({&"music": SoundSynth.music(2.0), &"party": SoundSynth.party_music(2.0)})
	assert_true(sound.is_party_music_playing())


func test_a_broken_save_gives_the_default_volumes() -> void:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f: FileAccess = FileAccess.open(save_dir.path_join(SaveStore.PROFILE_FILE), FileAccess.WRITE)
	f.store_string('{"audio": {"music": "fort", "sfx": 7}}')
	f.close()
	var reloaded: Node = _new_state()
	assert_eq(reloaded.music_volume, AudioMix.DEFAULT_MUSIC)
	assert_eq(reloaded.sfx_volume, 1.0, "un réglage trop haut est ramené à 1")
