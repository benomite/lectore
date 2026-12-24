class_name RoundScene
extends Control
## Une tournée jouée dans le village (P1-11, docs/01 « Boucle de jeu ») : le tri au bureau de
## poste, trois livraisons, le retour au bureau (tampon et récompense), puis le temps libre.
## SessionDirector compose la tournée ; cette scène guide le facteur et ouvre les exercices.
##
## L'enfant ne peut pas rester bloqué : la consigne est écrite, lue et relue par le bouton de
## lecture ; une flèche flotte au-dessus de la bonne porte ; arriver devant la porte suffit
## (pas de bouton à deviner) ; une mauvaise porte donne une réplique gentille ; un exercice finit
## toujours (RetryFlow) ; un gabarit introuvable est sauté au lieu de bloquer la tournée.

signal exercise_opened(exercise: Exercise)
signal phase_changed(phase: Phase)

enum Phase { IDLE, WALK, EXERCISE, RETURN, FREE }

const LINES_PATH: String = "res://data/round.json"
## Distance (au sol) à une porte pour y être arrivé.
const DOOR_RADIUS: float = 1.6
## Hauteur de la flèche au-dessus de la porte, et son rebond.
const MARKER_HEIGHT: float = 3.9
const MARKER_BOB: float = 0.25
## Place du tableau des cartes postales, sur la façade du bureau de poste (repère du bâtiment).
const BOARD_POSITION: Vector3 = Vector3(-2.4, 1.7, 1.3)
## Attente maximale de la fin d'une réplique avant l'étape suivante.
const SPEECH_WAIT_MS: int = 6000

## Lance la tournée à l'ouverture de la scène. Les tests la lancent eux-mêmes.
@export var autostart: bool = true

## Le directeur de tournée ; par défaut l'autoload SessionDirector (injectable pour les tests).
var director: Node = null
## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Attendre la fin des répliques entre deux étapes (les tests ne l'attendent pas).
var wait_for_speech: bool = true
var lines: Dictionary = {}
## Les habitants du village (data/characters/), par id.
var characters: Dictionary = {}
var phase: Phase = Phase.IDLE
var exercise: Exercise = null
## Le lieu à rejoindre (`PostOffice`, `HouseA`…), "" en temps libre.
var target: String = ""

var _wrong_door: String = ""
var _marker: Node3D
var _time: float = 0.0

@onready var _world: Node3D = $Village/WorldView/World/TestVillageWorld
@onready var _postman: Postman = _world.get_node("Postman") as Postman
@onready var _instruction: WordLabel = %Instruction
@onready var _bubble: WordLabel = %Bubble
@onready var _backdrop: ColorRect = %ExerciseBackdrop
@onready var _host: Control = %ExerciseHost
@onready var _return: RoundReturn = %Return
@onready var _inhabitant: InhabitantCard = %Inhabitant
@onready var _decor: PostOfficeDecor = _make_decor()
@onready var _board: PostcardBoard = _make_board()


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	lines = data.get("lines", {}) if data is Dictionary else {}
	characters = ContextPicker.load_characters()
	_backdrop.color = Color(Palette.PAPER, 0.92)
	_backdrop.visible = false
	_bubble.visible = false
	_return.visible = false
	_return.closed.connect(_on_return_closed)
	_marker = _make_marker()
	_marker.visible = false
	_world.add_child(_marker)
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"start_ambience")  # oiseaux, et la rivière quand on s'en approche
	if autostart:
		start.call_deferred()


func _exit_tree() -> void:
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"stop_ambience")


## Lance une tournée. `seed` < 0 : tirée par le directeur.
func start(seed: int = -1) -> void:
	if director == null:
		director = get_node(^"/root/SessionDirector")
	if not director.is_connected(&"step_started", _on_step_started):
		director.connect(&"step_started", _on_step_started)
	_return.speaker = speaker
	# Les décorations gagnées aux tournées d'avant remplissent le bureau (celle d'aujourd'hui, demain).
	_decor.show_owned(director.call(&"owned_rewards"), director.call(&"all_rewards"))
	_connect_postcards()
	refresh_postcards()
	director.call(&"start_round", seed)


## Le lieu (nom du bâtiment) dont le facteur est devant la porte, "" s'il n'est devant aucune.
func door_near_postman() -> String:
	for building: Building in _buildings():
		var to_door: Vector3 = building.door().global_position - _postman.global_position
		if Vector2(to_door.x, to_door.z).length() <= DOOR_RADIUS:
			return building.name
	return ""


## La porte d'un lieu, en coordonnées du monde.
func door_of(place: String) -> Vector3:
	var building: Building = _world.find_child(place, true, false) as Building
	return building.door().global_position if building != null else Vector3.ZERO


func instruction_text() -> String:
	return _instruction.text if _instruction.visible else ""


func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


func marker_position() -> Vector3:
	return _marker.global_position if _marker.visible else Vector3.INF


func inhabitant() -> InhabitantCard:
	return _inhabitant


## Le bureau de poste et ses décorations.
func decor() -> PostOfficeDecor:
	return _decor


## Le tableau des cartes postales trouvées.
func board() -> PostcardBoard:
	return _board


## Remet le tableau à jour d'après GameState (à l'ouverture, et après chaque carte trouvée).
func refresh_postcards() -> void:
	var state: Node = _game_state()
	if state != null:
		_board.show_found(state.get(&"postcards_found"), state.call(&"postcards"))


func return_screen() -> RoundReturn:
	return _return


func postman() -> Postman:
	return _postman


func _physics_process(delta: float) -> void:
	_time += delta
	if _marker.visible:
		var door: Vector3 = door_of(target)
		_marker.global_position = door + Vector3.UP * (MARKER_HEIGHT + sin(_time * 3.0) * MARKER_BOB)
		_marker.rotate_y(delta * 1.5)
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"set_river_gain", AudioMix.river_gain(_postman.global_position))
	if phase == Phase.WALK:
		_check_arrival()


# --- Cartes postales ---


func _game_state() -> Node:
	var state: Variant = director.get(&"game_state") if director != null else null
	return state if state is Node else get_node_or_null(^"/root/GameState")


func _connect_postcards() -> void:
	var state: Node = _game_state()
	if state != null and state.has_signal(&"postcard_found") and not state.is_connected(&"postcard_found", _on_postcard_found):
		state.connect(&"postcard_found", _on_postcard_found)


func _on_postcard_found(_id: String) -> void:
	refresh_postcards()


## Près du tableau, `interact` ou `read_aloud` lit la phrase de chaque carte trouvée.
func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed(&"interact") or event.is_action_pressed(&"read_aloud")):
		return
	if read_board() != "":
		get_viewport().set_input_as_handled()


## Lit les phrases des cartes trouvées si le facteur est près du tableau. Renvoie le texte lu.
func read_board() -> String:
	if phase == Phase.EXERCISE or phase == Phase.RETURN or not _board.is_near(_postman.global_position):
		return ""
	var text: String = _board.reading()
	_say(text)
	return text


# --- Étapes ---


func _on_step_started(step: Dictionary) -> void:
	if step.is_empty():
		return
	target = str(step["place"])
	_set_phase(Phase.WALK)
	_postman.controlled = true
	_marker.visible = true
	# La porte où l'on se tient déjà (celle qu'on vient de livrer) ne compte pas comme une erreur.
	_wrong_door = door_near_postman()
	_bubble.visible = false
	_inhabitant.hide_card()
	match str(step["kind"]):
		RoundBuilder.KIND_SORT:
			_show_instruction(str(lines.get("go_sort", "")))
		RoundBuilder.KIND_DELIVERY:
			_show_instruction(str((lines.get("go_delivery", {}) as Dictionary).get(target, "")))
		RoundBuilder.KIND_BIG:
			_show_instruction(str((lines.get("go_big", {}) as Dictionary).get(target, "")))
		_:
			_show_instruction(str(lines.get("go_return", "")))
	_check_arrival()


func _check_arrival() -> void:
	var near: String = door_near_postman()
	if near == target:
		_arrive()
	elif near != "" and near != _wrong_door:
		_wrong_door = near
		_say(str(lines.get("wrong_door", "")))
	elif near == "":
		_wrong_door = ""


func _arrive() -> void:
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_marker.visible = false
	_bubble.visible = false
	var step: Dictionary = director.call(&"current_step")
	if step["kind"] == RoundBuilder.KIND_RETURN:
		_set_phase(Phase.RETURN)
		_instruction.visible = false
		_return.open(director.call(&"finish_round"), lines)
		return
	if step["kind"] == RoundBuilder.KIND_SORT:
		_play_sfx(&"pickup")  # les colis sont ramassés au bureau de poste
	_open_exercise(step)


func _open_exercise(step: Dictionary) -> void:
	_set_phase(Phase.EXERCISE)
	exercise = director.call(&"instantiate", str(step["template"]))
	if exercise == null:
		# Gabarit introuvable : on saute l'étape plutôt que de bloquer la tournée.
		director.call(&"complete_step", [])
		return
	_instruction.visible = false
	await _greet(step.get("context", {}))
	_bubble.visible = false
	_backdrop.visible = true
	_host.add_child(exercise)
	exercise.item_missed.connect(func(_item_id: String) -> void: _inhabitant.wobble())
	exercise.item_succeeded.connect(func(_item_id: String) -> void: _inhabitant.celebrate())
	exercise.finished.connect(_on_exercise_finished, CONNECT_ONE_SHOT)
	exercise_opened.emit(exercise)
	exercise.start(step["request"])


func _on_exercise_finished(results: Array[ExerciseResult]) -> void:
	# Différé : `finished` part du milieu de l'exercice, qui finit de jouer sa réplique.
	_close_exercise.call_deferred(results)


## L'habitant ouvre la porte et salue le facteur (une phrase de 10 mots au plus, lue à voix haute)
## avant que l'exercice ne commence. Sans contexte (le tri au bureau de poste), personne ne salue.
func _greet(context: Dictionary) -> void:
	var data: Dictionary = characters.get(str(context.get("character", "")), {})
	_inhabitant.show_inhabitant(data)
	var greeting: String = str((context.get("lines", {}) as Dictionary).get("greeting", ""))
	if greeting == "":
		return
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", greeting)
	_say(greeting)
	if wait_for_speech:
		await _wait_speech()


func _close_exercise(results: Array[ExerciseResult]) -> void:
	await _wait_speech()
	_inhabitant.hide_card()
	if exercise != null:
		exercise.queue_free()
		exercise = null
	_backdrop.visible = false
	_instruction.visible = true
	var step: Dictionary = director.call(&"current_step")
	if step.get("kind", "") == RoundBuilder.KIND_DELIVERY:
		_play_sfx(&"delivered")
	director.call(&"complete_step", results)


func _on_return_closed() -> void:
	target = ""
	_set_phase(Phase.FREE)
	_instruction.visible = true
	_show_instruction(str(lines.get("free", "")))
	_postman.controlled = true


# --- Interne ---


func _set_phase(value: Phase) -> void:
	phase = value
	phase_changed.emit(value)


func _buildings() -> Array[Building]:
	var out: Array[Building] = []
	for node: Node in _world.find_children("*", "", true, false):
		if node is Building:
			out.append(node as Building)
	return out


func _show_instruction(text: String) -> void:
	_instruction.text = text
	_instruction.visible = text != ""
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)
	if text != "":
		speaker.call(text)


func _say(text: String) -> void:
	if text == "":
		return
	_bubble.text = text
	_bubble.visible = true
	speaker.call(text)


func _wait_speech() -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if not wait_for_speech or speech == null:
		return
	var started: int = Time.get_ticks_msec()
	while speech.call(&"is_speaking") and Time.get_ticks_msec() - started < SPEECH_WAIT_MS:
		await get_tree().process_frame


func _make_decor() -> PostOfficeDecor:
	var decor := PostOfficeDecor.new()
	decor.name = "Decor"
	_world.get_node("PostOffice").add_child(decor)
	return decor


func _make_board() -> PostcardBoard:
	var board := PostcardBoard.new()
	board.name = "PostcardBoard"
	board.position = BOARD_POSITION
	_world.get_node("PostOffice").add_child(board)
	return board


## La flèche au-dessus de la bonne porte : une pointe vers le bas, terre cuite, sans texte.
func _make_marker() -> Node3D:
	var arrow := MeshInstance3D.new()
	arrow.name = "Marker"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.45
	mesh.bottom_radius = 0.0
	mesh.height = 0.8
	mesh.radial_segments = 4
	arrow.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Palette.TERRACOTTA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow.material_override = material
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return arrow


func _play_sfx(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
