extends Node
## Autoload Sound : l'ambiance sonore du village (docs/07 « Sons et musique »).
## - musique douce, dès le lancement : écran titre et village ; elle baisse seule pendant qu'un
##   texte est lu à voix haute (`Speech.is_speaking`) ;
## - ambiances du village (oiseaux, rivière près de l'eau) : `start_ambience` / `stop_ambience` ;
## - effets courts : `play_sfx(&"step")`… (voir SoundSynth.SFX). Aucun n'est un son d'échec ;
## - deux réglages de volume (musique, effets) choisis par le parent, gardés par GameState.
## Les sons viennent de SoundSynth (rien à importer), fabriqués une fois, hors du fil principal.

signal volumes_changed

const BUS_MUSIC: StringName = &"Music"
const BUS_EFFECTS: StringName = &"Effects"
const BUS_AMBIENCE: StringName = &"Ambience"
const EFFECT_VOICES: int = 4
const LOG_SIZE: int = 1024

## Faux pour les tests : rien n'est fabriqué ni joué tant qu'ils ne le demandent pas.
var autoload_assets: bool = true
## Réglages, de 0 à 1 (le parent les change : `set_music_volume`, `set_sfx_volume`).
var music_volume: float = AudioMix.DEFAULT_MUSIC
var sfx_volume: float = AudioMix.DEFAULT_SFX
## Facteur de baisse en cours (1 = plein ; `AudioMix.DUCK_LEVEL` pendant la lecture).
var duck: float = 1.0
## Dit si un texte est lu en ce moment. Par défaut l'autoload Speech ; les tests le remplacent.
var speech_probe: Callable = _speech_is_speaking
## Le dépositaire des réglages ; par défaut l'autoload GameState (injectable pour les tests).
var game_state: Node = null
## Les derniers effets demandés, du plus ancien au plus récent (suivi, tests).
var played: Array[StringName] = []

var _streams: Dictionary = {}  # nom -> AudioStreamWAV, rempli quand la fabrication est finie
var _music: AudioStreamPlayer
var _river: AudioStreamPlayer
var _birds: AudioStreamPlayer
var _wheel: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _ambience_wanted: bool = false
var _party_wanted: bool = false
var _music_hushed: bool = false
var _river_gain: float = 0.0
var _thread: Thread = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_music = _make_player(BUS_MUSIC)
	_river = _make_player(BUS_AMBIENCE)
	_birds = _make_player(BUS_AMBIENCE)
	_wheel = _make_player(BUS_AMBIENCE)
	for i: int in EFFECT_VOICES:
		_voices.append(_make_player(BUS_EFFECTS))
	var state: Node = _state()
	if state != null:
		music_volume = AudioMix.sanitize(state.get(&"music_volume"), music_volume)
		sfx_volume = AudioMix.sanitize(state.get(&"sfx_volume"), sfx_volume)
	_apply_volumes()
	if autoload_assets:
		SoundSynth.cancelled = false
		_thread = Thread.new()
		_thread.start(_build_all)


func _exit_tree() -> void:
	# Fermer le jeu (ou une scène seule, pour la capture) n'attend jamais la fin de la fabrication.
	if _thread != null and _thread.is_started():
		SoundSynth.cancelled = true
		_thread.wait_to_finish()


func _process(delta: float) -> void:
	var next: float = AudioMix.duck_step(duck, bool(speech_probe.call()), delta)
	if not is_equal_approx(next, duck):
		duck = next
		_apply_volumes()


# --- Réglages du parent ---


func set_music_volume(value: float) -> void:
	music_volume = AudioMix.sanitize(value, music_volume)
	_changed()


func set_sfx_volume(value: float) -> void:
	sfx_volume = AudioMix.sanitize(value, sfx_volume)
	_changed()


# --- Jouer ---


## Joue un effet court. Un nom inconnu, ou un son pas encore prêt, ne fait aucun bruit.
func play_sfx(sound: StringName) -> void:
	played.append(sound)
	if played.size() > LOG_SIZE:
		played.pop_front()
	var stream: AudioStreamWAV = _streams.get(sound)
	if stream == null:
		return
	var voice: AudioStreamPlayer = _voices[0]
	for candidate: AudioStreamPlayer in _voices:
		if not candidate.playing:
			voice = candidate
			break
	voice.stream = stream
	voice.pitch_scale = 1.0 if sound != &"step" else randf_range(0.9, 1.1)
	voice.play()


## Les ambiances du village : oiseaux partout, rivière selon `set_river_gain`.
func start_ambience() -> void:
	_ambience_wanted = true
	_play_ambience()


func stop_ambience() -> void:
	_ambience_wanted = false
	_river.stop()
	_birds.stop()


## L'intensité de la rivière (0 à 1), fixée d'après la position du facteur (`AudioMix.river_gain`).
func set_river_gain(gain: float) -> void:
	_river_gain = clampf(gain, 0.0, 1.0)
	_river.volume_db = AudioMix.bus_db(_river_gain)


func set_wheel_gain(gain: float) -> void:
	_wheel.volume_db = AudioMix.bus_db(clampf(gain, 0.0, 1.0))
	if gain <= 0.0:
		_wheel.stop()
	elif not _wheel.playing and _streams.has(&"wheel"):
		_wheel.stream = _streams[&"wheel"]
		_wheel.play()


func hush_the_music(hushed: bool) -> void:
	if hushed == _music_hushed:
		return
	_music_hushed = hushed
	if hushed:
		_music.stop()
	else:
		_play_music()


func is_music_playing() -> bool:
	return _music != null and _music.playing


## L'air de fête remplace la musique douce, jusqu'à `stop_party_music`.
func start_party_music() -> void:
	_party_wanted = true
	_play_music()


func stop_party_music() -> void:
	_party_wanted = false
	_play_music()


func is_party_music_playing() -> bool:
	return _party_wanted and is_music_playing() and _music.stream == _streams.get(&"party")


func is_ambience_playing() -> bool:
	return _birds != null and _birds.playing


## Reçoit les sons fabriqués (nom -> flux) et lance la musique, et l'ambiance si elle est attendue.
## Appelé depuis le fil de fabrication ; les tests l'appellent avec ce qu'ils veulent.
func install_assets(streams: Dictionary) -> void:
	_streams = streams
	_play_music()
	if _ambience_wanted:
		_play_ambience()


# --- Interne ---


func _build_all() -> void:
	var streams: Dictionary = {}
	var music: AudioStreamWAV = SoundSynth.music()
	if SoundSynth.cancelled:
		return
	streams[&"music"] = music
	streams[&"party"] = SoundSynth.party_music()
	for id: StringName in SoundSynth.AMBIENCES:
		streams[id] = SoundSynth.ambience(id)
	for id: StringName in SoundSynth.SFX:
		if SoundSynth.cancelled:
			return
		streams[id] = SoundSynth.sfx(id)
	install_assets.call_deferred(streams)


func _play_music() -> void:
	var wanted: AudioStream = _streams.get(&"party" if _party_wanted else &"music")
	if _music_hushed or wanted == null or (_music.stream == wanted and _music.playing):
		return
	_music.stream = wanted
	_music.play()


func _play_ambience() -> void:
	var river: AudioStream = _streams.get(&"river")
	var birds: AudioStream = _streams.get(&"birds")
	if river != null and not _river.playing:
		_river.stream = river
		_river.play()
	if birds != null and not _birds.playing:
		_birds.stream = birds
		_birds.play()
	set_river_gain(_river_gain)


## Applique les volumes aux bus, enregistre le réglage chez GameState (qui sauvegarde).
func _changed() -> void:
	_apply_volumes()
	var state: Node = _state()
	if state != null and state.has_method(&"set_audio_volumes"):
		state.call(&"set_audio_volumes", music_volume, sfx_volume)
	volumes_changed.emit()


func _apply_volumes() -> void:
	_set_bus(BUS_MUSIC, AudioMix.bus_db(music_volume, duck))
	_set_bus(BUS_AMBIENCE, AudioMix.bus_db(sfx_volume * AudioMix.AMBIENCE_LEVEL, duck))
	_set_bus(BUS_EFFECTS, AudioMix.bus_db(sfx_volume))


func _set_bus(bus: StringName, db: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, db)


func _make_buses() -> void:
	for bus: StringName in [BUS_MUSIC, BUS_EFFECTS, BUS_AMBIENCE]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var index: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, &"Master")


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _state() -> Node:
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	return game_state


func _speech_is_speaking() -> bool:
	var speech: Node = get_node_or_null(^"/root/Speech")
	return speech != null and bool(speech.call(&"is_speaking"))
