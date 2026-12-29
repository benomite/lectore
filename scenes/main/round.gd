class_name RoundScene
extends Control
## Une tournée jouée dans le village (P1-11, docs/01 « Boucle de jeu ») : trois livraisons, le retour au bureau (tampon et récompense), puis le temps libre.
## SessionDirector compose la tournée ; cette scène guide le facteur et ouvre les exercices.
##
## L'enfant ne peut pas rester bloqué : la consigne est écrite, lue et relue par le bouton de
## lecture ; une flèche flotte au-dessus de la bonne porte ; arriver devant la porte suffit
## (pas de bouton à deviner) ; une mauvaise porte donne une réplique gentille ; un exercice finit
## toujours (RetryFlow) ; un gabarit introuvable est sauté au lieu de bloquer la tournée.

signal exercise_opened(exercise: Exercise)
signal phase_changed(phase: Phase)

enum Phase { IDLE, WALK, EXERCISE, RETURN, FREE, PARTY, LESSON, WELCOME }

const LINES_PATH: String = "res://data/round.json"
## Distance (au sol) à une porte pour y être arrivé.
const DOOR_RADIUS: float = 1.6
const STILL_SPEED: float = 0.3
const STOP_AT_DOOR_S: float = 0.3
## Calque de l'album : au-dessus du HUD (11), du retour (12) et de la carte du village (13).
const ALBUM_LAYER: int = 14
## Calque de la présentation d'un mot : celui du retour (12), sous la carte du village (13).
const PRESENTATION_LAYER: int = 12
## Calque du rideau de la tournée : au-dessus de tout, il cache les coupes de caméra (#385).
const CURTAIN_LAYER: int = 15
## Hauteur de la flèche au-dessus de la porte, et son rebond.
const MARKER_HEIGHT: float = 3.9
const MARKER_BOB: float = 0.25
## La flèche jaune peinte au sol : à quelle distance du facteur elle se pose, sa taille (largeur, longueur
## de la pointe, longueur de la hampe), et à quelle distance (au sol) de la porte elle laisse la place
## à la flèche de la porte.
const GUIDE_AHEAD: float = 2.4
const GUIDE_WIDTH: float = 1.3
const GUIDE_HEAD_LENGTH: float = 0.9
const GUIDE_SHAFT_LENGTH: float = 1.1
const GUIDE_GROUND_LIFT: float = 0.06
const GUIDE_HANDOVER_DISTANCE: float = 7.0
## Pied du tableau des cartes postales (repère du bâtiment) : un panneau sur poteaux, planté au sol à
## gauche du bureau de poste, à côté de ses murs (ni devant sa porte ni devant ses fenêtres).
const BOARD_POSITION: Vector3 = Vector3(-4.2, 0.0, 0.4)
## Pied du tableau de la carte, de l'autre côté du bureau de poste (repère du bâtiment), et
## la distance (au sol) à laquelle `interact` l'ouvre. Il n'y a pas de bouton de carte (invariant n°8).
const MAP_BOARD_POSITION: Vector3 = Vector3(3.6, 0.0, 0.4)
## Le panneau de la carte (largeur, hauteur) et la feuille peinte qui y est punaisée.
const MAP_PANEL: Vector2 = Vector2(1.0, 0.74)
const MAP_SHEET: Vector2 = Vector2(0.84, 0.58)
const MAP_BOARD_RADIUS: float = 1.8
## Attente maximale de la fin d'une réplique avant l'étape suivante.
const SPEECH_WAIT_MS: int = 6000
## Distance (au sol) à une carte postale cachée pour la ramasser.
const POSTCARD_RADIUS: float = 1.3
## Distance (au sol) à un habitant du village pour qu'il parle.
const VILLAGER_RADIUS: float = 2.0
## Taille (m) d'un habitant du village sur sa planche (une vue : un tiers de la planche, comme le facteur).
const VILLAGER_SHEET_SIZE: Vector2 = Vector2(1.17, 1.98)
## Où ses pieds touchent le sol sur la planche : la ligne de pieds commune des planches (y = 1085 sur 1152).
const VILLAGER_SHEET_GROUND: float = 1085.0 / 1152.0
## Temps (s) avant que `interact` puisse finir la fête : l'appui qui ferme le retour ne la ferme pas aussitôt.
const PARTY_MIN_SECONDS: float = 1.5
## Pied de l'affiche de la leçon (repère du bâtiment), à droite du tableau de la carte.
const POSTER_POSITION: Vector3 = Vector3(5.4, 0.0, 0.4)
const SPOT_POMPON: StringName = &"pompon"
## Où Pompon, le chat du bureau de poste, attend le facteur au début de la tournée.
const POMPON_HOME: Vector3 = Vector3(-1.4, 0.0, -7.4)
## Combien de pas derrière le facteur il trotte, à quelle distance de la porte il s'arrête, et à quelle
## distance il vient se frotter.
const POMPON_FOLLOW_DISTANCE: float = 1.8
const POMPON_DOOR_DISTANCE: float = 1.0
const POMPON_RUB_DISTANCE: float = 0.6
const POSTMAN_HEAD_HEIGHT: float = 1.6
## Écart horizontal, en pixels d'écran, entre la tête du facteur et sa bulle du temps libre.
const BUBBLE_BESIDE_POSTMAN: float = 90.0
## L'habitant qui accueille le facteur devant le bureau de poste, et où il se tient (par rapport à la porte).
const WELCOMER: String = "mme_farine"
const WELCOMER_OFFSET: Vector3 = Vector3(-2.0, 0.0, 1.6)
## Temps (s) qu'une phrase de l'accueil reste affichée après sa lecture, quand l'enfant la lit lui-même.
const WELCOME_LINGER_SECONDS: float = 1.5

## Lance la tournée à l'ouverture de la scène (`begin` : l'accueil, puis la tournée). Les tests la lancent eux-mêmes.
@export var autostart: bool = true

## Durée (s) de chaque moitié du fondu qui mène du village au décor d'une livraison, et du décor au village.
@export var fade_seconds: float = 0.35

## Le directeur de tournée ; par défaut l'autoload SessionDirector (injectable pour les tests).
var director: Node = null
## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Attendre la fin des répliques entre deux étapes (les tests ne l'attendent pas).
var wait_for_speech: bool = true
## Le profil (lieux livrés…) ; par défaut celui du directeur, sinon l'autoload GameState (injectable pour les tests).
var game_state: Node = null
var lines: Dictionary = {}
## Les habitants du village (data/characters/), par id.
var characters: Dictionary = {}
var phase: Phase = Phase.IDLE
## Attend la fin d'une phrase de l'accueil (`stage` : `greeting`, `job`, `move`, `move_ok`, `short`, `why_exercise`…).
## Par défaut la fin de sa lecture ; les tests et les aperçus le remplacent (un aperçu s'y arrête).
var opening_pace: Callable = _pace_by_speech
## La phrase de l'accueil dite en ce moment, `&""` hors accueil.
var opening_stage: StringName = &""
var exercise: Exercise = null
## Le lieu à rejoindre (`PostOffice`, `HouseA`…), "" en temps libre.
var target: String = ""

var _place: PlaceSet = null
var _controls: ControlsLesson = null
## Le contrôle que l'habitant attend en ce moment : un bouton pressé avant qu'on le demande ne compte pas.
var _curtain: ColorRect
var _awaited_control: StringName = &""
## Vrai tant que l'enfant n'a fini aucune tournée : chaque écran dit aussi pourquoi.
var _guided: bool = false
var _doors_already_here: Array[String] = []
var _last_postman_position: Vector3 = Vector3.ZERO
var _standing_still_s: float = 0.0
## « Va voir la boulangerie ! » : la consigne du temps libre qui mène à la nouveauté du village.
var _growth_go: String = ""
## La phrase du bouton de la carte telle qu'elle est écrite, "" quand elle n'a pas été donnée.
var _map_intro_shown: String = ""
var _marker: Node3D
var _guide: MeshInstance3D
var _ways: WalkingWays = null
var _signs: VillageSigns
var _map: VillageMap
var _map_board: Node3D
var _album: PostcardAlbum
var _presentation: WordPresentationCard
var _reveal: PostcardReveal
var _riddle: WordLabel
## La devinette de la carte cachée est due à l'écran (elle ne s'affiche que si aucune autre bulle ne parle).
var _riddle_wanted: bool = false
var _postcard: Node3D
var _postcard_id: String = ""
## Les habitants du village (hors maisons) déjà arrivés, par id, et celui à qui le facteur parle.
var _villagers: Dictionary = {}
var _talking_to: String = ""
var _spot_said: String = ""
var _time: float = 0.0
## La fête de la semaine, donnée par le retour : une phrase par invité (VillageParty.toasts) et l'objet notable.
var _party_toasts: Array[Dictionary] = []
var _party_notable_text: String = ""
var _party_decor: PartyDecor = null
var _party_guests: Dictionary = {}
var _party_age: float = 0.0
var _party_talking_to: String = ""
## La leçon de la règle (#340), la phase où elle a été ouverte, ce qui suit sa fermeture, et si le facteur est
## devant l'affiche qui la rouvre.
var _lesson: LessonCard
var _lesson_from: Phase = Phase.IDLE
var _lesson_then: Callable = Callable()
var _poster_was_near: bool = false

@onready var _world: Node3D = $Village/WorldView/World/PostOfficeSquare
@onready var _postman: Postman = _world.get_node("Postman") as Postman
@onready var _instruction: WordLabel = %Instruction
@onready var _bubble: WordLabel = %Bubble
@onready var _backdrop: ColorRect = %ExerciseBackdrop
@onready var _host: Control = %ExerciseHost
@onready var _return: RoundReturn = %Return
@onready var _inhabitant: InhabitantCard = %Inhabitant
@onready var _pompon: Pompon = _make_pompon()
@onready var _decor: PostOfficeDecor = _make_decor()
@onready var _board: PostcardBoard = _make_board()
@onready var _poster: LessonPoster = _make_poster()


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	lines = data.get("lines", {}) if data is Dictionary else {}
	characters = ContextPicker.load_characters()
	_backdrop.color = Color(Palette.PAPER, Palette.EXERCISE_VEIL_ALPHA)
	_backdrop.visible = false
	_bubble.visible = false
	_return.visible = false
	_return.closed.connect(_on_return_closed)
	_lesson = LessonCard.new()
	_lesson.name = "Lesson"
	_lesson.speaker = func(text: String) -> void: speaker.call(text)
	_lesson.closed.connect(_on_lesson_closed)
	_host.add_child(_lesson)
	_map = _make_map()
	_setup_village_places()
	_signs = _make_signs()
	_map_board = _make_map_board()
	_album = PostcardAlbum.new()
	_album.name = "Album"
	_album.visible = false
	_album.closed.connect(_on_album_closed)
	var album_layer := CanvasLayer.new()  # au-dessus du HUD et du retour : aucun autre texte ne le recouvre
	album_layer.name = "AlbumLayer"
	album_layer.layer = ALBUM_LAYER
	add_child(album_layer)
	var curtain_layer := CanvasLayer.new()
	curtain_layer.name = "CurtainLayer"
	curtain_layer.layer = CURTAIN_LAYER
	add_child(curtain_layer)
	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = Palette.PAPER
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.modulate.a = 0.0
	curtain_layer.add_child(_curtain)
	var presentation_layer := CanvasLayer.new()
	presentation_layer.name = "PresentationLayer"
	presentation_layer.layer = PRESENTATION_LAYER
	add_child(presentation_layer)
	_presentation = WordPresentationCard.new()
	_presentation.name = "WordPresentation"
	presentation_layer.add_child(_presentation)
	_reveal = PostcardReveal.new()
	_reveal.name = "PostcardReveal"
	album_layer.add_child(_reveal)
	album_layer.add_child(_album)
	_marker = _make_marker()
	_marker.visible = false
	_world.add_child(_marker)
	_guide = _make_guide()
	_guide.visible = false
	_world.add_child(_guide)
	refresh_growth()
	_riddle = _bubble.duplicate() as WordLabel
	_riddle.unique_name_in_owner = false
	_riddle.name = "RiddleCard"
	_riddle.visible = false
	_bubble.get_parent().add_child(_riddle)
	var hints: Node = get_node_or_null(^"/root/InputHints")
	if hints != null:
		hints.connect(&"device_changed", _rename_map_button)
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"start_ambience")  # oiseaux, et la rivière quand on s'en approche
	if autostart:
		begin.call_deferred()


func _exit_tree() -> void:
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"stop_ambience")


## Lance une tournée telle que le jeu la donne : l'accueil au village d'abord, puis la tournée.
func begin(seed: int = -1) -> void:
	_prepare()
	await _welcome()
	director.call(&"start_round", seed)


## Lance une tournée sans accueil. `seed` < 0 : tirée par le directeur.
func start(seed: int = -1) -> void:
	_prepare()
	director.call(&"start_round", seed)


func _prepare() -> void:
	if director == null:
		director = get_node(^"/root/SessionDirector")
	if not director.is_connected(&"step_started", _on_step_started):
		director.connect(&"step_started", _on_step_started)
	_return.speaker = speaker
	_poster.visible = not (director.call(&"lesson_rule") as Dictionary).is_empty()
	_watch_growth()
	# Les décorations gagnées aux tournées d'avant remplissent le bureau (celle d'aujourd'hui, demain).
	_decor.show_owned(director.call(&"owned_rewards"), director.call(&"all_rewards"))
	_connect_villagers()
	refresh_villagers()
	_connect_postcards()
	refresh_postcards()
	refresh_growth()


## La tournée quitte l'écran : le directeur la garde à son étape.
func leave_for_later() -> void:
	if director != null:
		director.call(&"save_for_later")


## La carte du village (ouverte au tableau de la carte, en temps libre).
func village_map() -> VillageMap:
	return _map


## Le profil qui garde les lieux livrés, ou null.
func state() -> Node:
	if game_state != null:
		return game_state
	if director != null and director.get(&"game_state") != null:
		return director.get(&"game_state") as Node
	return get_node_or_null(^"/root/GameState")


## Ouvre ou ferme la carte ; elle n'existe qu'en temps libre. Rend vrai si elle est ouverte ensuite.
func toggle_map() -> bool:
	if phase != Phase.FREE:
		return false
	if _map.is_open():
		_map.close()
		return false
	var known: Array[String] = ["PostOffice"]
	var profile: Node = state()
	if profile != null:
		known = profile.call(&"known_places")
	_refresh_village_places()
	known.append_array(_open_places())  # un lieu ouvert se montre sur la carte, livré ou non
	_map.open(known, _postman_ground())
	return true


## Vrai si le facteur est devant le tableau de la carte (et pas devant une porte).
func near_map_board() -> bool:
	if door_near_postman() != "":
		return false
	var to_board: Vector3 = _postman.global_position - _map_board.global_position
	return Vector2(to_board.x, to_board.z).length() <= MAP_BOARD_RADIUS


func _postman_ground() -> Vector2:
	return Vector2(_postman.global_position.x, _postman.global_position.z)


## La phrase qui présente le bouton de la carte, avec son nom pour l'appareil actif.
func map_intro_line() -> String:
	return _line_naming_button("map_intro", &"interact")


## La phrase du cadeau de l'habitant : le vélo, et le nom du bouton de sa sonnette pour l'appareil actif.
func bike_gift_line() -> String:
	return _line_naming_button("bike_gift", &"bell")


func _line_naming_button(line_id: String, action: StringName) -> String:
	var hints: Node = get_node_or_null(^"/root/InputHints")
	var device: StringName = hints.get(&"profile") if hints != null else InputHints.KEYBOARD
	return PostmanName.fill(str(lines.get(line_id, "")).replace("{%s}" % action, InputHints.glyph_for(device, action)))


## Le lieu (nom du bâtiment) dont le facteur est devant la porte, "" s'il n'est devant aucune.
func door_near_postman() -> String:
	var doors: Array[String] = doors_near_postman()
	return doors[0] if not doors.is_empty() else ""


## Tous les lieux dont le facteur est devant la porte (deux portes voisines peuvent se chevaucher).
func doors_near_postman() -> Array[String]:
	var doors: Array[String] = []
	for building: Building in _buildings():
		var to_door: Vector3 = building.door().global_position - _postman.global_position
		if Vector2(to_door.x, to_door.z).length() <= DOOR_RADIUS:
			doors.append(building.name)
	return doors


## La porte d'un lieu, en coordonnées du monde.
func door_of(place: String) -> Vector3:
	var building: Building = _world.find_child(place, true, false) as Building
	return building.door().global_position if building != null else Vector3.ZERO


func instruction_text() -> String:
	return _instruction.text if _instruction.visible else ""


func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


## La devinette affichée en temps libre, "" quand il n'y en a pas.
func riddle_text() -> String:
	return _riddle.text if _riddle.visible else ""


## L'id de la carte postale cachée en ce moment, "" quand il n'y en a pas.
func hidden_postcard_id() -> String:
	return _postcard_id if _postcard != null else ""


func marker_position() -> Vector3:
	return _marker.global_position if _marker.visible else Vector3.INF


## Le sens (au sol, normé) où pointe la flèche peinte au sol, `Vector3.ZERO` quand elle n'est pas là.
func guide_direction() -> Vector3:
	if not _guide.visible:
		return Vector3.ZERO
	return Vector3(-sin(_guide.rotation.y), 0.0, -cos(_guide.rotation.y))


func inhabitant() -> InhabitantCard:
	return _inhabitant


## Les panneaux de rue et de lieu du village.
func signs() -> VillageSigns:
	return _signs


## Le bureau de poste et ses décorations.
func decor() -> PostOfficeDecor:
	return _decor


## Le tableau des cartes postales trouvées.
func board() -> PostcardBoard:
	return _board


## Remet le tableau à jour d'après GameState (à l'ouverture, et après chaque carte trouvée).
func refresh_postcards() -> void:
	var profile: Node = state()
	if profile != null:
		_board.show_found(profile.get(&"postcards_found"), profile.call(&"postcards"))


func return_screen() -> RoundReturn:
	return _return


func postman() -> Postman:
	return _postman


## Pompon, le chat du bureau de poste.
func pompon() -> Pompon:
	return _pompon


## Au tableau de la carte, `interact` l'ouvre (jeu libre) ; carte ouverte, `interact` la ferme et
## `read_aloud` lit une étiquette (la carte s'en charge). Près du tableau des cartes postales,
## `interact` ou `read_aloud` lit la phrase de chaque carte trouvée.
func _unhandled_input(event: InputEvent) -> void:
	if _lesson.is_open():
		return  # la leçon passe d'une étape à l'autre avec `interact` ; `read_aloud` relit la ligne visée (ReadAloud)
	if _album.is_open():
		if event.is_action_pressed(&"interact"):
			_album.close()
			get_viewport().set_input_as_handled()
		return  # `read_aloud` lit l'étiquette visée de l'album (ReadAloud)
	if phase == Phase.WELCOME:
		_watch_controls_buttons(event)
		return  # `read_aloud` relit la phrase dite (ReadAloud)
	if phase == Phase.PARTY:
		_handle_party_input(event)
		return
	if event.is_action_pressed(&"interact") and phase == Phase.FREE and near_map_board():
		toggle_map()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact") and near_poster():
		open_lesson()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact") and near_board():
		open_album()
		get_viewport().set_input_as_handled()
		return
	var reads: bool = event.is_action_pressed(&"read_aloud")
	if not reads and not event.is_action_pressed(&"interact"):
		return
	if reads and read_board() != "":
		get_viewport().set_input_as_handled()
		return
	var near: String = villager_near_postman()
	if phase == Phase.FREE and near != "" and door_near_postman() == "":
		talk_to(near)  # `interact` ou `read_aloud` répète ce qu'il a dit
		get_viewport().set_input_as_handled()
	elif phase == Phase.FREE and not reads and spot_near_postman() != "":
		visit_spot(spot_near_postman())
		get_viewport().set_input_as_handled()


## À la fête, `interact` la finit (une fois les premières secondes passées) ; `read_aloud` répète ce que dit
## l'invité le plus proche.
func _handle_party_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and _party_age >= PARTY_MIN_SECONDS:
		end_party()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"read_aloud") and party_guest_near_postman() != "":
		_say(party_line(party_guest_near_postman()))
		get_viewport().set_input_as_handled()


## L'album des cartes postales (ouvert au tableau des cartes, en temps libre).
func album() -> PostcardAlbum:
	return _album


## La carte trouvée, retournée en grand avant de partir à l'album.
func postcard_reveal() -> PostcardReveal:
	return _reveal


## Ouvre l'album : les cartes trouvées en gros, les autres en emplacements vides.
func open_album() -> void:
	var profile: Node = state()
	var found: Array = profile.get(&"postcards_found") if profile != null else []
	var cards: Array = profile.call(&"postcards") if profile != null else []
	_album.set_texts(str(lines.get("title_album", "")), str(lines.get("album_back", "")))
	_postman.controlled = false  # le facteur reste en place tant que l'album est ouvert
	_postman.walk_direction = Vector3.ZERO
	_album.open(found, cards)


## L'album se ferme : le facteur reprend la main (jeu libre seulement, comme avant l'ouverture).
func _on_album_closed() -> void:
	_postman.controlled = true


## La leçon de la règle de la semaine.
func lesson() -> LessonCard:
	return _lesson


## Ouvre la leçon complète de la règle de la semaine, en marchant ou en temps libre (l'affiche du bureau de
## poste, et le bouton d'une erreur la rouvrent). Rend vrai si elle s'est ouverte : il y faut une règle.
func open_lesson() -> bool:
	if not (phase in [Phase.WALK, Phase.FREE]) or director == null or (director.call(&"lesson_rule") as Dictionary).is_empty():
		return false
	_show_lesson(RuleLesson.FULL, Callable())
	return true


## Vrai si le facteur est devant l'affiche de la leçon (en marchant ou en temps libre, et pas devant une porte).
func near_poster() -> bool:
	return _poster.visible and phase in [Phase.WALK, Phase.FREE] and door_near_postman() == "" and _poster.is_near(_postman.global_position)


func poster_line() -> String:
	return _line_naming_button("lesson_poster", &"interact")


## L'habitant qui donne la leçon : celui de la première livraison de la tournée, sinon le premier du village.
func _teacher() -> Dictionary:
	for step: Dictionary in director.get(&"steps"):
		if str(step.get("kind", "")) == RoundBuilder.KIND_DELIVERY:
			return characters.get(ContextPicker.character_of(str(step["place"]), characters), {})
	var ids: Array = characters.keys()
	ids.sort()
	return characters[ids[0]] if not ids.is_empty() else {}


func _show_lesson(mode: String, then: Callable) -> void:
	_lesson_from = phase
	_lesson_then = then
	_set_phase(Phase.LESSON)
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_instruction.visible = false
	_bubble.visible = false
	_inhabitant.show_inhabitant(_teacher())
	_backdrop.visible = true
	ExerciseFrame.anchor_to(_host, ExerciseFrame.LETTER_PAGE)
	_lesson.open(RuleLesson.steps(director.call(&"lesson_rule"), mode), _line_naming_button("lesson_next", &"interact"))


## La leçon est finie : la page se rend au village, le facteur reprend la main là où il était, puis ce qui devait suivre.
func _on_lesson_closed() -> void:
	_backdrop.visible = false
	ExerciseFrame.anchor_to(_host, Rect2(0, 0, 1, 1))
	_inhabitant.hide_card()
	_set_phase(_lesson_from)
	_postman.controlled = _lesson_from in [Phase.WALK, Phase.FREE]
	_instruction.visible = _instruction.text != ""
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null and _instruction.visible:
		reader.call(&"set_instruction", _instruction.text)
	var then: Callable = _lesson_then
	_lesson_then = Callable()
	if then.is_valid():
		then.call()


## Devant l'affiche, une phrase dit ce qu'elle est et comment la lire ; en s'éloignant, elle se range.
func _check_poster() -> void:
	var near: bool = near_poster()
	if near == _poster_was_near:
		return
	_poster_was_near = near
	if near:
		_say(poster_line())
	elif _bubble.text == poster_line():
		_bubble.visible = false


## Vrai si le facteur est devant le tableau des cartes (jeu libre, et pas devant une porte).
func near_board() -> bool:
	return phase == Phase.FREE and door_near_postman() == "" and _board.is_near(_postman.global_position)


func _physics_process(delta: float) -> void:
	_time += delta
	if _map.is_open():
		if near_map_board():
			_map.set_postman(_postman_ground())
		else:
			_map.close()  # s'éloigner du tableau referme la carte
	_update_guide()
	_show_one_bubble()
	_place_bubbles()
	if _marker.visible:
		var door: Vector3 = door_of(target)
		_marker.global_position = door + Vector3.UP * (MARKER_HEIGHT + sin(_time * 3.0) * MARKER_BOB)
		_marker.rotate_y(delta * 1.5)
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"set_river_gain", AudioMix.river_gain(_postman.global_position))
	for village_place: VillagePlace in _village_places():
		village_place.update_near(_postman.global_position)
	_signs.update_near(_postman.global_position, not phase in [Phase.EXERCISE, Phase.RETURN, Phase.LESSON])
	_move_pompon(delta)
	if phase == Phase.WALK:
		_check_poster()
		_track_standing_still(delta)
		_check_arrival()
	elif phase == Phase.FREE:
		_check_poster()
		_check_postcard()  # sans attendre : la lecture de la phrase se fait dans la coroutine
		_check_villagers()
		_check_spot_bubble()
	elif phase == Phase.PARTY:
		_party_age += delta
		_check_party_guests()
	elif phase == Phase.WELCOME and _awaited_control == &"move":
		_controls.observe_position(_postman.global_position)


# --- Pompon ---


## Pompon se frotte au facteur tant qu'il ronronne ; en marche il trotte à quelques pas derrière lui ;
## pendant la livraison puis au retour il attend à la porte ; en temps libre il reste où il est.
func _move_pompon(delta: float) -> void:
	if _pompon.is_purring():
		_pompon.trot_toward(_postman.global_position, POMPON_RUB_DISTANCE, delta)
	elif phase == Phase.WALK:
		_pompon.trot_toward(_postman.global_position, POMPON_FOLLOW_DISTANCE, delta)
	elif phase in [Phase.EXERCISE, Phase.RETURN] and target != "":
		_pompon.trot_toward(door_of(target), POMPON_DOOR_DISTANCE, delta)


func _make_pompon() -> Pompon:
	var cat := Pompon.new()
	cat.name = "Pompon"
	cat.position = POMPON_HOME
	_world.add_child(cat)
	return cat


# --- Cartes postales ---


func _connect_postcards() -> void:
	var profile: Node = state()
	if profile != null and profile.has_signal(&"postcard_found") and not profile.is_connected(&"postcard_found", _on_postcard_found):
		profile.connect(&"postcard_found", _on_postcard_found)


func _on_postcard_found(_id: String) -> void:
	refresh_postcards()


## Lit les phrases des cartes trouvées si le facteur est près du tableau. Renvoie le texte lu.
## Jeu libre seulement, et jamais devant une porte : celle du bureau est dans la zone du tableau,
## et la consigne ou la devinette gardent la main.
func read_board() -> String:
	if _album.is_open() or not near_board():
		return ""
	var text: String = _board.reading()
	_say(text)
	return text


# --- Habitants du village (croissance, data/village_growth.json) ---


func _connect_villagers() -> void:
	var profile: Node = state()
	if profile != null and profile.has_signal(&"village_grown") and not profile.is_connected(&"village_grown", _on_village_grown):
		profile.connect(&"village_grown", _on_village_grown)


func _on_village_grown(_steps: Array) -> void:
	refresh_villagers()
	_refresh_village_places()


## Pose dans le village chaque habitant dont l'étape `inhabitant` est franchie (et qui vit dehors :
## `spot`). Il reste pour de bon : l'historique des tournées ne se vide pas. Sans profil, personne.
func refresh_villagers() -> void:
	var profile: Node = state()
	var unlocked: Array = profile.call(&"unlocked_growth") if profile != null else []
	for step: Dictionary in _growth_steps(profile):
		if str(step.get("kind", "")) != "inhabitant" or not unlocked.has(step.get("id", "")):
			continue
		var id: String = str(step.get("target", ""))
		var data: Dictionary = characters.get(id, {})
		if data.is_empty() or not data.has("spot") or not data.has("speech") or _villagers.has(id):
			continue
		var spot: Array = data["spot"]
		var villager: Node3D = _make_villager(data, Vector3(float(spot[0]), 0.0, float(spot[1])))
		_world.add_child(villager)
		_villagers[id] = villager


func _growth_steps(profile: Node) -> Array[Dictionary]:
	if profile == null:
		return []
	return profile.call(&"growth_steps")


## Les ids des habitants du village présents en ce moment (hors maisons).
func villager_ids() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in _villagers:
		out.append(str(id))
	return out


## Le nœud d'un habitant du village, null s'il n'a pas (encore) emménagé.
func villager(id: String) -> Node3D:
	return _villagers.get(id) as Node3D


## L'habitant du village dont le facteur est tout près, "" si personne.
func villager_near_postman() -> String:
	for id: Variant in _villagers:
		var to_villager: Vector3 = (_villagers[id] as Node3D).global_position - _postman.global_position
		if Vector2(to_villager.x, to_villager.z).length() <= VILLAGER_RADIUS:
			return str(id)
	return ""


## Ce que dit un habitant : son bonjour, puis sa demande.
func villager_line(id: String) -> String:
	var speech: Dictionary = (characters.get(id, {}) as Dictionary).get("speech", {})
	return (str(speech.get("greeting", "")) + " " + str(speech.get("request", ""))).strip_edges()


## Sa bulle sur l'étiquette nette, lue à voix haute. Rend le texte dit.
func talk_to(id: String) -> String:
	var text: String = villager_line(id)
	var profile: Node = state()
	if profile != null and profile.call(&"bike_due", id):
		text = bike_gift_line()
		profile.call(&"give_bike")
		_refresh_bike()
	_say(text)
	_talking_to = id
	return text


## Le coin vivant du village où `interact` fait réagir quelque chose : Pompon d'abord, puis la fontaine, la
## cloche, les canards. `&""` si le facteur n'est près d'aucun.
func spot_near_postman() -> StringName:
	if _pompon.is_near(_postman.global_position):
		return SPOT_POMPON
	var life: VillageLife = _world.get_node_or_null(^"Life") as VillageLife
	return life.spot_near(_postman.global_position) if life != null else &""


## Le coin réagit (éclaboussure, cloche, canards, ronron) et sa phrase drôle, lue à voix haute, s'affiche.
## Rend le texte dit.
func visit_spot(spot_id: StringName) -> String:
	if spot_id == SPOT_POMPON:
		_pompon.purr()
	else:
		(_world.get_node(^"Life") as VillageLife).react(spot_id)
	var text: String = spot_line(spot_id)
	_say(text)
	_spot_said = text
	return text


func spot_line(spot_id: StringName) -> String:
	return str((lines.get("spots", {}) as Dictionary).get(String(spot_id), ""))


func _check_spot_bubble() -> void:
	if _spot_said != "" and spot_near_postman() == &"":
		if _bubble.text == _spot_said:
			_bubble.visible = false
		_spot_said = ""


## S'approcher d'un habitant du village le fait parler (comme une porte : pas de bouton à trouver) ;
## s'en éloigner range sa bulle. Jeu libre seulement.
func _check_villagers() -> void:
	for id: Variant in _villagers:
		_face_postman(_villagers[id] as Node3D)
	var near: String = villager_near_postman()
	if near == _talking_to:
		return
	if near == "":
		if _bubble.text in [villager_line(_talking_to), bike_gift_line()]:
			_bubble.visible = false
		_talking_to = ""
		return
	if door_near_postman() == "":
		talk_to(near)


## L'habitant du village : un personnage peint en pied, pieds au sol, comme le facteur (planche de trois
## vues, `InhabitantLook.sheet`, #319). La vue montrée suit où il regarde : vers le facteur (`_face_postman`).
func _make_villager(data: Dictionary, spot: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Villager_%s" % data["id"]
	root.position = spot
	var sprite := PaintedSprite.new()
	sprite.name = "Painting"
	root.add_child(sprite)
	sprite.painting = InhabitantLook.sheet(data)
	sprite.size = VILLAGER_SHEET_SIZE
	sprite.ground = VILLAGER_SHEET_GROUND
	sprite.region = Postman.SHEET_VIEWS[&"front"]
	return root


## Tourne l'habitant vers le facteur : la vue de sa planche qui montre ce côté, vu par la caméra.
func _face_postman(villager_node: Node3D) -> void:
	var sprite: PaintedSprite = villager_node.get_node("Painting") as PaintedSprite
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view_basis: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	var shown: Dictionary = Postman.facing_view(_postman.global_position - villager_node.global_position, view_basis)
	sprite.region = Postman.SHEET_VIEWS[shown["view"]]
	sprite.flip_h = shown["mirrored"]


# --- Accueil : l'habitant, le métier, les contrôles ---


## L'accueil du village, avant la première étape : au tout début, l'habitant se présente, dit le métier du
## facteur puis fait essayer chaque contrôle une fois ; ensuite, une seule phrase de bienvenue. Une tournée
## reprise n'a pas d'accueil. Sans profil, il n'y en a pas non plus.
func _welcome() -> void:
	var profile: Node = state()
	if profile == null:
		return
	_guided = (profile.call(&"history") as Array).is_empty()
	if not (profile.call(&"round_resume") as Dictionary).is_empty():
		return
	_set_phase(Phase.WELCOME)
	_postman.controlled = false
	var host: Dictionary = characters.get(WELCOMER, {})
	_inhabitant.show_inhabitant(host)
	var neighbour: Node3D = _make_villager(host, door_of("PostOffice") + WELCOMER_OFFSET) if not host.is_empty() else null
	if neighbour != null:
		_world.add_child(neighbour)
		_face_postman(neighbour)
	if bool(profile.get(&"welcome_done")):
		await _tell(&"short", "short_greeting")
	else:
		await _tell(&"greeting", "welcome_greeting")
		await _tell(&"job", "welcome_job")
		await _teach_controls()
		profile.call(&"mark_welcome_done")
		await _tell(&"go", "welcome_go")
	if neighbour != null:
		neighbour.queue_free()
	_inhabitant.hide_card()
	_bubble.visible = false
	opening_stage = &""


## Chaque contrôle à son tour : la phrase qui le nomme (avec le bouton de l'appareil), puis un bravo. Le
## contrôle compte dès que la phrase paraît, même pendant qu'elle est lue ; ensuite on attend la fin de la lecture.
func _teach_controls() -> void:
	_controls = ControlsLesson.new()
	_postman.controlled = true
	while not _controls.is_done():
		var action: StringName = _controls.current()
		_awaited_control = action
		await _tell(action, "welcome_%s" % action, action)
		while _controls.current() == action:
			await get_tree().process_frame
		_awaited_control = &""
		await _tell(StringName("%s_ok" % action), "welcome_%s_ok" % action)
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO


## L'habitant dit la phrase `line_id` (sur l'étiquette nette, lue à voix haute), puis on attend sa fin.
## `button` : l'action dont le nom du bouton est dans la phrase.
func _tell(stage: StringName, line_id: String, button: StringName = &"") -> void:
	opening_stage = stage
	var text: String = _line_naming_button(line_id, button) if button != &"" else PostmanName.fill(str(lines.get(line_id, "")))
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)
	_say(text)
	await opening_pace.call(stage)


func _pace_by_speech(_stage: StringName) -> void:
	if not wait_for_speech:
		return
	await _wait_speech()
	await get_tree().create_timer(WELCOME_LINGER_SECONDS).timeout


func _watch_controls_buttons(event: InputEvent) -> void:
	for action: StringName in ControlsLesson.BUTTONS:
		if action == _awaited_control and event.is_action_pressed(action):
			_controls.press(action)


## Les contrôles de l'accueil, null avant qu'ils ne commencent.
func controls() -> ControlsLesson:
	return _controls


## Le premier jour : ce que dit l'écran, et pourquoi, jusqu'à la première tournée finie.
func _with_why(text: String, kind: String) -> String:
	if not _guided:
		return text
	var why: Variant = (lines.get("first_walk", {}) as Dictionary).get(kind, "")
	if why is Dictionary:
		why = (why as Dictionary).get(target, "")
	return (text + " " + str(why)).strip_edges()


## Avant son exercice, le premier jour : l'habitant dit à quoi il sert.
func _explain_exercise(kind: String) -> void:
	var why: String = str((lines.get("first_exercise", {}) as Dictionary).get(kind, ""))
	if not _guided or why == "":
		return
	opening_stage = StringName("why_%s" % kind)
	_say(why)
	await opening_pace.call(opening_stage)
	opening_stage = &""


# --- Étapes ---


func _on_step_started(step: Dictionary) -> void:
	if step.is_empty():
		return
	var lesson_mode: String = director.call(&"lesson_due")
	if lesson_mode == "":
		_begin_step(step)
	else:
		_show_lesson(lesson_mode, _begin_step.bind(step))


func _begin_step(step: Dictionary) -> void:
	target = str(step["place"])
	_set_phase(Phase.WALK)
	_postman.controlled = true
	_refresh_bike()
	_ways = WalkingWays.new(_world.get_world_3d(), _postman)
	_update_guide()
	_doors_already_here = doors_near_postman()
	_last_postman_position = _postman.global_position
	_standing_still_s = 0.0
	_bubble.visible = false
	_inhabitant.hide_card()
	match str(step["kind"]):
		RoundBuilder.KIND_DELIVERY:
			_show_instruction(_with_why(str((lines.get("go_delivery", {}) as Dictionary).get(target, "")), "delivery"))
		RoundBuilder.KIND_BIG:
			_show_instruction(_with_why(str((lines.get("go_big", {}) as Dictionary).get(target, "")), "big"))
		_:
			_show_instruction(_with_why(str(lines.get("go_return", "")), "return"))
	_check_arrival()


## En marche, une flèche jaune au sol devant le facteur montre la porte ; près de la porte, c'est la
## pointe terre cuite qui rebondit au-dessus d'elle qui dit « c'est ici ». Ni l'une ni l'autre ailleurs.
func _update_guide() -> void:
	var walking: bool = phase == Phase.WALK and target != ""
	var to_door: Vector3 = door_of(target) - _postman.global_position if walking else Vector3.ZERO
	to_door.y = 0.0
	var near_door: bool = walking and to_door.length() <= GUIDE_HANDOVER_DISTANCE
	_marker.visible = near_door
	_guide.visible = walking and not near_door
	if not _guide.visible:
		return
	var heading: Vector3 = _ways.heading(_postman.global_position, door_of(target))
	_guide.global_position = _postman.global_position + heading * GUIDE_AHEAD
	_guide.global_position.y = _postman.global_position.y + GUIDE_GROUND_LIFT
	_guide.rotation = Vector3(0.0, atan2(-heading.x, -heading.z), 0.0)


func _track_standing_still(delta: float) -> void:
	var here: Vector3 = _postman.global_position
	var speed: float = here.distance_to(_last_postman_position) / delta
	_last_postman_position = here
	_standing_still_s = _standing_still_s + delta if speed < STILL_SPEED else 0.0


func _check_arrival() -> void:
	var near: Array[String] = doors_near_postman()
	if near.has(target):
		_arrive()
		return
	var still_here: Array[String] = []
	var new_doors: Array[String] = []
	for door: String in near:
		if _doors_already_here.has(door):
			still_here.append(door)
		else:
			new_doors.append(door)
	_doors_already_here = still_here
	if new_doors.is_empty() or _standing_still_s < STOP_AT_DOOR_S:
		return
	_doors_already_here.append_array(new_doors)
	_say(str(lines.get("wrong_door", "")))


func _arrive() -> void:
	_postman.on_bike = false
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_marker.visible = false
	_guide.visible = false
	_bubble.visible = false
	var step: Dictionary = director.call(&"current_step")
	if step["kind"] == RoundBuilder.KIND_RETURN:
		_set_phase(Phase.RETURN)
		_instruction.visible = false
		var summary: Dictionary = director.call(&"finish_round")
		_party_toasts.assign(summary.get("party", []))
		_party_notable_text = str((summary.get("notable", {}) as Dictionary).get("text", ""))
		_growth_go = ""
		for grown: Variant in summary.get("growth", []):
			if grown is Dictionary and str((grown as Dictionary).get("go", "")) != "":
				_growth_go = str((grown as Dictionary)["go"])  # la dernière étape gagnée
		_return.open(summary, lines)
		return
	_open_exercise(step)


func _open_exercise(step: Dictionary) -> void:
	_set_phase(Phase.EXERCISE)
	exercise = director.call(&"instantiate", str(step["template"]))
	if exercise == null:
		# Gabarit introuvable : on saute l'étape plutôt que de bloquer la tournée.
		director.call(&"complete_step", [])
		return
	_instruction.visible = false
	await _enter_place(str(step["place"]))
	await _greet(step.get("context", {}), str(step["place"]))
	await _explain_exercise(str(step["kind"]))
	_bubble.visible = false
	await _present_words(step)
	# Le fond papier sert à un exercice sans décor et à la lettre dictée, dont la
	# page prend l'écran moins la carte de l'habitant : le décor la rendrait illisible, le cadre du lieu la réduirait.
	var letter_page: bool = step["kind"] == RoundBuilder.KIND_BIG
	_backdrop.visible = _place == null or letter_page
	if letter_page:
		ExerciseFrame.anchor_to(_host, ExerciseFrame.LETTER_PAGE)
	_host.add_child(exercise)
	if _place != null:
		ExerciseFrame.fit_layers(exercise, ExerciseFrame.frame_of(_place, str(step["kind"]), exercise))
		if exercise.performs_in(_place):
			_inhabitant.hide_card()
	exercise.item_missed.connect(func(_item_id: String) -> void:
		_inhabitant.wobble()
		_pompon.tilt_head())
	exercise.item_succeeded.connect(func(_item_id: String) -> void: _inhabitant.celebrate())
	exercise.finished.connect(_on_exercise_finished, CONNECT_ONE_SHOT)
	exercise_opened.emit(exercise)
	exercise.start(step["request"])
	if _place != null and not letter_page:
		ExerciseFrame.fit_page(exercise, _host)


## Chaque mot que l'étape fait paraître pour la première fois de la semaine est présenté (#344) : sa carte
## est lue à voix haute, et l'enfant la ferme quand il a fini de la lire.
func _present_words(step: Dictionary) -> void:
	for presentation: Dictionary in director.call(&"presentations_due", step):
		var spoken: String = WordPresentation.spoken(presentation)
		var reader: Node = get_node_or_null(^"/root/ReadAloud")
		if reader != null:
			reader.call(&"set_instruction", spoken)
		_presentation.show_word(presentation, str(lines.get("continue", "")))
		speaker.call(spoken)
		await _presentation.closed


## La carte qui présente un mot de la semaine.
func word_presentation() -> WordPresentationCard:
	return _presentation


## Le décor de la livraison en cours, ou null (le tri au bureau de poste n'en a pas).
func place_set() -> PlaceSet:
	return _place


## Le rideau se ferme sur le village, la caméra se pose dans le décor du bâtiment (table `PlaceSets`), le rideau
## s'ouvre : l'enfant ne voit jamais la route de la caméra. L'exercice s'y pose dans son cadre.
## Sans décor pour ce bâtiment, l'exercice se joue sur le village, sans fond.
func _enter_place(building_id: String) -> void:
	var scene: PackedScene = PlaceSets.scene_for(building_id)
	if scene == null:
		return
	await _fade_curtain(1.0)
	_place = scene.instantiate() as PlaceSet
	_world.add_child(_place)
	_place.place_at(PlaceSets.ORIGIN)
	ExerciseFrame.anchor_to(_host, _place.exercise_frame)
	var camera: GuidedCamera = _world.get_node_or_null("Camera") as GuidedCamera
	if camera != null:
		camera.enter_set(_place.shot(), _place.fov)
	await _fade_curtain(0.0)


## Le rideau de papier passe à l'opacité `opacity` en `fade_seconds` ; sans durée, il y est d'un coup.
func _fade_curtain(opacity: float) -> void:
	if fade_seconds <= 0.0:
		_curtain.modulate.a = opacity
		return
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, "modulate:a", opacity, fade_seconds)
	await fade.finished


## Le rideau est déjà fermé : le décor s'en va et la caméra revient au village, à la porte.
func _leave_place() -> void:
	_backdrop.visible = false
	ExerciseFrame.anchor_to(_host, Rect2(0, 0, 1, 1))
	var camera: GuidedCamera = _world.get_node_or_null("Camera") as GuidedCamera
	if camera != null:
		camera.leave_set()
	if _place != null:
		_place.queue_free()
		_place = null


func _on_exercise_finished(results: Array[ExerciseResult]) -> void:
	# Différé : `finished` part du milieu de l'exercice, qui finit de jouer sa réplique.
	_close_exercise.call_deferred(results)


## L'habitant ouvre la porte et salue le facteur (une phrase de 10 mots au plus, lue à voix haute)
## avant que l'exercice ne commence. Sans contexte, l'habitant de la maison livrée est là sans saluer
## (#260 : il réagit aux réponses) ; au bureau de poste (le tri), personne.
func _greet(context: Dictionary, building: String) -> void:
	var id: String = str(context.get("character", ""))
	if id == "":
		id = ContextPicker.character_of(building, characters)
	_inhabitant.show_inhabitant(characters.get(id, {}))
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
	var in_place: bool = _place != null
	if in_place:
		await _fade_curtain(1.0)
	_inhabitant.hide_card()
	if exercise != null:
		exercise.queue_free()
		exercise = null
	_leave_place()
	if in_place:
		await _fade_curtain(0.0)
	_instruction.visible = _instruction.text != ""
	if results.any(func(result: ExerciseResult) -> bool: return result.success):
		_pompon.purr()
	var step: Dictionary = director.call(&"current_step")
	if step.get("kind", "") == RoundBuilder.KIND_DELIVERY:
		_play_sfx(&"delivered")
	if step.get("kind", "") in [RoundBuilder.KIND_DELIVERY, RoundBuilder.KIND_BIG]:
		var profile: Node = state()
		if profile != null:
			profile.call(&"record_place", str(step.get("place", "")))
	director.call(&"complete_step", results)


func _on_return_closed() -> void:
	target = ""
	if not _party_toasts.is_empty():
		begin_party()
		return
	_begin_free_time()


## La fête du village : la place décorée, les habitants rassemblés (chacun a une phrase pour l'enfant), l'air
## de fête, et l'objet notable de la semaine offert. Elle dure tant que l'enfant ne la finit pas (`end_party`).
func begin_party() -> void:
	_set_phase(Phase.PARTY)
	_party_age = 0.0
	_postman.controlled = true
	for id: Variant in _villagers:
		(_villagers[id] as Node3D).visible = false
	_party_decor = PartyDecor.new()
	_party_decor.name = "PartyDecor"
	_world.add_child(_party_decor)
	var spots: Array[Vector3] = PartyDecor.guest_spots(_party_toasts.size())
	for i: int in _party_toasts.size():
		var id: String = str(_party_toasts[i]["id"])
		var guest: Node3D = _make_villager(characters.get(id, {}), spots[i])
		guest.name = "PartyGuest_%s" % id
		_world.add_child(guest)
		_party_guests[id] = guest
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"start_party_music")
	_show_instruction(party_instruction())


## Ce que dit la fête à l'arrivée : son titre, l'objet notable donné, puis comment la finir.
func party_instruction() -> String:
	var parts := PackedStringArray([str(lines.get("party_title", ""))])
	if _party_notable_text != "":
		parts.append(str(lines.get("party_notable", "")).replace("{notable}", _party_notable_text))
	parts.append(_line_naming_button("party_go", &"interact"))
	return " ".join(parts)


## La fête est finie : la place redevient la place normale et le temps libre commence.
func end_party() -> void:
	if phase != Phase.PARTY:
		return
	_party_decor.queue_free()
	_party_decor = null
	for id: Variant in _party_guests:
		(_party_guests[id] as Node3D).queue_free()
	_party_guests.clear()
	_party_toasts.clear()
	_party_notable_text = ""
	_party_talking_to = ""
	_bubble.visible = false
	for id: Variant in _villagers:
		(_villagers[id] as Node3D).visible = true
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"stop_party_music")
	_begin_free_time()


## Le décor de la fête, null hors fête.
func party_decor() -> PartyDecor:
	return _party_decor


## Les invités de la fête présents, par id d'habitant.
func party_guest_ids() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in _party_guests:
		out.append(str(id))
	return out


func party_guest(id: String) -> Node3D:
	return _party_guests.get(id) as Node3D


## L'invité dont le facteur est tout près, "" si personne.
func party_guest_near_postman() -> String:
	var nearest: String = ""
	var nearest_distance: float = VILLAGER_RADIUS
	for id: Variant in _party_guests:
		var to_guest: Vector3 = (_party_guests[id] as Node3D).global_position - _postman.global_position
		var distance: float = Vector2(to_guest.x, to_guest.z).length()
		if distance <= nearest_distance:
			nearest = str(id)
			nearest_distance = distance
	return nearest


## Ce qu'un invité dit de la semaine de l'enfant, "" s'il n'est pas à la fête.
func party_line(id: String) -> String:
	for toast: Dictionary in _party_toasts:
		if str(toast["id"]) == id:
			return str(toast["text"])
	return ""


## S'approcher d'un invité le fait parler (sa phrase sur l'étiquette nette, lue à voix haute) ; s'en éloigner
## range sa bulle.
func _check_party_guests() -> void:
	var near: String = party_guest_near_postman()
	if near == _party_talking_to:
		return
	_party_talking_to = near
	if near == "":
		_bubble.visible = false
		return
	_say(party_line(near))


func _begin_free_time() -> void:
	_set_phase(Phase.FREE)
	_instruction.visible = _instruction.text != ""
	_postman.controlled = true
	_refresh_bike()
	_show_next_postcard()


## Une fois le vélo donné, le facteur l'enfourche entre deux portes ; devant une porte, il en descend.
func _refresh_bike() -> void:
	var profile: Node = state()
	_postman.on_bike = profile != null and bool(profile.get(&"bike_given")) and phase != Phase.EXERCISE and phase != Phase.RETURN


## La consigne qui mène à la nouveauté du village, dite une seule fois ; "" sans nouveauté.
func _take_growth_go() -> String:
	var go: String = _growth_go
	_growth_go = ""
	return go


## Ce qu'il y a à faire en temps libre (la carte, les habitants, les cartes postales), puis la consigne
## qui mène à la nouveauté du village et la phrase du bouton de la carte, quand elles sont à dire.
func _free_time_line() -> String:
	return (str(lines.get("free", "")) + " " + _take_growth_go() + " " + _take_map_intro()).strip_edges()


## Le bouton de la carte est présenté une seule fois : sa phrase, ou "" si elle a déjà été dite.
func _take_map_intro() -> String:
	var profile: Node = state()
	if profile == null or bool(profile.get(&"map_introduced")):
		return ""
	var intro: String = map_intro_line()
	if intro != "":
		profile.call(&"mark_map_introduced")
	_map_intro_shown = intro
	return intro


## L'enfant change d'appareil pendant que la phrase du bouton de la carte est écrite : elle nomme
## désormais le bouton de l'appareil qu'il tient.
func _rename_map_button(_profile: StringName) -> void:
	if _map_intro_shown == "" or not _instruction.text.contains(_map_intro_shown):
		return
	var intro: String = map_intro_line()
	_instruction.text = _instruction.text.replace(_map_intro_shown, intro)
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", str(reader.get(&"last_instruction")).replace(_map_intro_shown, intro))
	_map_intro_shown = intro


# --- Jeu libre : la carte postale cachée ---


## Montre la devinette de la prochaine carte et la pose dans le village ; sans carte à chercher,
## ni devinette ni objet : seule la phrase du temps libre reste.
func _show_next_postcard() -> void:
	_clear_postcard()
	var profile: Node = state()
	var card: Dictionary = profile.call(&"next_postcard") if profile != null else {}
	if card.is_empty():
		_riddle_wanted = false
		_show_one_bubble()
		_show_instruction(_free_time_line())
		return
	_postcard_id = str(card.get("id", ""))
	var at: Array = card.get("position", [0, 0])
	_postcard = _make_postcard()
	_world.add_child(_postcard)
	_postcard.global_position = Vector3(float(at[0]), 0.35, float(at[1]))
	var intro: String = _free_time_line()
	_instruction.text = intro
	_instruction.visible = intro != ""
	_bubble.visible = false
	var riddle: String = str(card.get("riddle", ""))
	_riddle.text = riddle
	_riddle_wanted = true
	_show_one_bubble()
	var spoken: String = (riddle + " " + intro).strip_edges()
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", spoken)
	speaker.call(spoken)


func _clear_postcard() -> void:
	if _postcard != null:
		_postcard.queue_free()
		_postcard = null
	_postcard_id = ""


func _check_postcard() -> void:
	if _postcard == null:
		return
	var to_card: Vector3 = _postcard.global_position - _postman.global_position
	if Vector2(to_card.x, to_card.z).length() > POSTCARD_RADIUS:
		return
	var profile: Node = state()
	var card: Dictionary = profile.call(&"next_postcard")
	profile.call(&"record_postcard_found", _postcard_id)
	_clear_postcard()
	_riddle_wanted = false
	_show_one_bubble()
	_play_sfx(&"pickup")
	_reveal.show_card(card)
	_say(str(card.get("text", "")))
	await _wait_speech()  # la phrase finit avant la devinette suivante
	_reveal.send_to_album()
	if phase == Phase.FREE:
		_show_next_postcard()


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
	_show_one_bubble()
	speaker.call(text)


## Une seule bulle à la fois : la devinette de la carte cachée s'efface tant qu'une autre bulle parle.
func _show_one_bubble() -> void:
	_riddle.visible = _riddle_wanted and not _bubble.visible


## En temps libre, la bulle se pose à côté du facteur, à l'écran ; sinon elle reprend sa place sous la consigne.
func _place_bubbles() -> void:
	var beside_postman: bool = phase == Phase.FREE
	var camera: Camera3D = _world.get_node_or_null("Camera") as Camera3D
	for bubble: WordLabel in [_bubble, _riddle]:
		bubble.top_level = beside_postman and camera != null
		if not bubble.top_level or not bubble.visible:
			continue
		var ratio: Vector2 = get_viewport().get_visible_rect().size / camera.get_viewport().get_visible_rect().size
		var head: Vector2 = camera.unproject_position(_postman.global_position + Vector3.UP * POSTMAN_HEAD_HEIGHT) * ratio
		var room: Vector2 = get_viewport().get_visible_rect().size - bubble.get_combined_minimum_size() - Vector2.ONE * WordLabel.SCREEN_MARGIN
		var wanted: Vector2 = head + Vector2(BUBBLE_BESIDE_POSTMAN, -bubble.get_combined_minimum_size().y)
		bubble.position = wanted.clamp(Vector2.ONE * WordLabel.SCREEN_MARGIN, room.max(Vector2.ONE * WordLabel.SCREEN_MARGIN)).round()


func _wait_speech() -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if not wait_for_speech or speech == null:
		return
	var started: int = Time.get_ticks_msec()
	while speech.call(&"is_speaking") and Time.get_ticks_msec() - started < SPEECH_WAIT_MS:
		await get_tree().process_frame


## Le village grandit (#191) : chaque maison dont une étape `light` est débloquée s'allume.
## Sans effet pour ce qui est déjà allumé ; sans profil, le village reste tel quel.
func refresh_growth() -> void:
	var profile: Node = state()
	if profile == null or not profile.has_method(&"unlocked_growth"):
		return
	var unlocked: Array = profile.call(&"unlocked_growth")
	var steps: Array = profile.call(&"growth_steps")
	for building: Building in _buildings():
		building.show_growth(unlocked, steps)


## La carte : un lieu par bâtiment du village (lus dans la scène, pas dans une liste fixe), puis
## les lieux qui ont ouvert (`_refresh_village_places`).
func _make_map() -> VillageMap:
	var map := VillageMap.new()
	map.name = "Map"
	map.names = lines.get("places", {})
	map.speaker = func(text: String) -> void: speaker.call(text)
	add_child(map)
	_map = map
	_refresh_village_places()
	return map


## Les lieux qui s'ouvrent au fil des tournées (clôture, barrière, panneaux), lus dans la scène.
func _village_places() -> Array[VillagePlace]:
	var out: Array[VillagePlace] = []
	for node: Node in _world.find_children("*", "", true, false):
		if node is VillagePlace:
			out.append(node as VillagePlace)
	return out


## Les panneaux du lieu : « Fermé… pour l'instant ! » et son nom (data/round.json).
func _setup_village_places() -> void:
	var names: Dictionary = lines.get("places", {})
	for village_place: VillagePlace in _village_places():
		village_place.configure(str(lines.get("closed_sign", "")), str(names.get(village_place.place_id, village_place.place_id)))
	_refresh_village_places()
	_watch_growth()


## Les lieux ouverts du profil (`GameState.open_places`) ; rien sans profil.
func _open_places() -> Array[String]:
	var out: Array[String] = []
	var profile: Node = state()
	if profile != null and profile.has_method(&"open_places"):
		out.append_array(profile.call(&"open_places"))
	return out


## Ouvre les lieux dont l'étape est débloquée, et les met sur la carte (une fois ouverts seulement).
func _refresh_village_places() -> void:
	var open: Array[String] = _open_places()
	var on_map: Array[Dictionary] = []
	for building: Building in _buildings():
		on_map.append({"name": String(building.name), "position": Vector2(building.global_position.x, building.global_position.z)})
	for village_place: VillagePlace in _village_places():
		village_place.refresh(open)
		if village_place.is_open():
			on_map.append({"name": village_place.place_id, "position": Vector2(village_place.global_position.x, village_place.global_position.z)})
	if _map != null:
		_map.places.clear()
		_map.places.append_array(on_map)
		if _map.is_open():
			_map.rebuild()


## Quand le village grandit, les lieux se rafraîchissent (connecté une seule fois).
func _watch_growth() -> void:
	var profile: Node = state()
	if profile != null and profile.has_signal(&"village_grown") and not profile.is_connected(&"village_grown", _on_village_grown):
		profile.connect(&"village_grown", _on_village_grown)


func _make_signs() -> VillageSigns:
	var signs := VillageSigns.new()
	signs.name = "Signs"
	_world.add_child(signs)
	signs.build(lines.get("signs", {}).get("streets", {}), lines.get("places", {}))
	return signs


func _make_decor() -> PostOfficeDecor:
	var decor := PostOfficeDecor.new()
	decor.name = "Decor"
	_world.get_node("PostOffice").add_child(decor)
	return decor


## Le tableau de la carte (#211) : un panneau de bois peint sur poteaux (`NoticeBoard`), planté au sol,
## et punaisée dessus une carte du village peinte en formes simples (la rivière, la rue, les maisons, un
## jardin), sans aucun texte. Jamais une feuille blanche vide.
func _make_map_board() -> Node3D:
	var root := Node3D.new()
	root.name = "MapBoard"
	root.position = MAP_BOARD_POSITION
	var face: Vector3 = NoticeBoard.build(root, MAP_PANEL)
	var sheet: MeshInstance3D = NoticeBoard.part("Sheet", Vector3(MAP_SHEET.x, MAP_SHEET.y, 0.02), PostcardBoard.CARD_PAPER)
	sheet.position = face + Vector3(0.0, 0.0, 0.01)
	root.add_child(sheet)
	# Ce qui est dessiné sur la carte : (nom, taille sur la feuille, centre sur la feuille, angle, couleur).
	var drawing: Array[Array] = [
		["River", Vector2(0.09, 0.56), Vector2(0.06, 0.0), 0.35, Palette.RIVER_BLUE],
		["Street", Vector2(0.8, 0.07), Vector2(0.0, -0.1), 0.0, Palette.OCHRE],
		["Garden", Vector2(0.2, 0.14), Vector2(0.27, 0.15), 0.0, Palette.LINDEN],
		["House0", Vector2(0.09, 0.08), Vector2(-0.3, 0.02), 0.0, Palette.TERRACOTTA],
		["House1", Vector2(0.09, 0.08), Vector2(-0.14, 0.04), 0.0, Palette.TERRACOTTA],
		["House2", Vector2(0.09, 0.08), Vector2(0.26, -0.2), 0.0, Palette.TERRACOTTA],
	]
	for spec: Array in drawing:
		var mark_size: Vector2 = spec[1]
		var at: Vector2 = spec[2]
		var mark: MeshInstance3D = NoticeBoard.part(String(spec[0]), Vector3(mark_size.x, mark_size.y, 0.01), spec[4] as Color)
		mark.position = face + Vector3(at.x, at.y, 0.025)
		mark.rotation.z = float(spec[3])
		root.add_child(mark)
	_world.get_node("PostOffice").add_child(root)
	return root


func _make_board() -> PostcardBoard:
	var board := PostcardBoard.new()
	board.name = "PostcardBoard"
	board.position = BOARD_POSITION
	_world.get_node("PostOffice").add_child(board)
	return board


## L'affiche de la leçon (#340) : cachée tant que la semaine n'a pas de règle.
func _make_poster() -> LessonPoster:
	var poster := LessonPoster.new()
	poster.name = "LessonPoster"
	poster.position = POSTER_POSITION
	poster.visible = false
	_world.get_node("PostOffice").add_child(poster)
	return poster


## La carte postale cachée : un petit rectangle de papier posé au sol, sans texte ni flèche.
func _make_postcard() -> Node3D:
	var card := MeshInstance3D.new()
	card.name = "Postcard"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.6, 0.06, 0.4)
	card.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Palette.PAPER
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	card.material_override = material
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return card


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


## La flèche jaune posée au sol : une hampe et une pointe à plat, la pointe vers -Z, sans texte.
func _make_guide() -> MeshInstance3D:
	var half: float = GUIDE_WIDTH / 2.0
	var tail: float = GUIDE_SHAFT_LENGTH + GUIDE_HEAD_LENGTH
	var outline: Array[Vector2] = [
		Vector2(-half / 2.0, 0.0), Vector2(-half / 2.0, -GUIDE_SHAFT_LENGTH), Vector2(-half, -GUIDE_SHAFT_LENGTH),
		Vector2(0.0, -tail), Vector2(half, -GUIDE_SHAFT_LENGTH), Vector2(half / 2.0, -GUIDE_SHAFT_LENGTH), Vector2(half / 2.0, 0.0),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for corner: int in [0, 1, 5, 0, 5, 6, 2, 3, 4]:
		surface.add_vertex(Vector3(outline[corner].x, 0.0, outline[corner].y))
	var arrow := MeshInstance3D.new()
	arrow.name = "Guide"
	arrow.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Palette.ARROW_YELLOW
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
