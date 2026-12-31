class_name RoundScene
extends Control
## Une tournée jouée dans le village (P1-11, docs/01 « Boucle de jeu ») : trois livraisons, le retour au bureau (tampon et récompense), puis le temps libre.
## SessionDirector compose la tournée ; cette scène guide le facteur et ouvre les exercices.
##
## L'enfant ne peut pas rester bloqué : l'adresse est écrite sur le colis qu'il porte, et le bouton de
## lecture la fait lire ; un oiseau bleu vole devant lui et se pose sur la bonne porte ; arriver devant la porte suffit
## (pas de bouton à deviner) ; devant une mauvaise porte, l'oiseau vient le chercher ; un exercice finit
## toujours (RetryFlow) ; un gabarit introuvable est sauté au lieu de bloquer la tournée.

signal exercise_opened(exercise: Exercise)
signal phase_changed(phase: Phase)

enum Phase { IDLE, WALK, EXERCISE, RETURN, FREE, PARTY, LESSON, WELCOME, LOADING }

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
## Distance (au sol) à la porte où l'oiseau bleu quitte le facteur pour s'y poser.
const PERCH_DISTANCE: float = 7.0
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
const GUEST_RADIUS: float = 2.0
const RESIDENT_BODY_RADIUS: float = 0.35
const GREETING_DISTANCE: float = 5.0
const INHABITANT_HEIGHT: float = 1.7
## Temps (s) avant que `interact` puisse finir la fête : l'appui qui ferme le retour ne la ferme pas aussitôt.
const PARTY_MIN_SECONDS: float = 1.5
## Pied de l'affiche de la leçon (repère du bâtiment), à droite du tableau de la carte.
const POSTER_POSITION: Vector3 = Vector3(5.4, 0.0, 0.4)
## Où Pompon, le chat du bureau de poste, attend le facteur au début de la tournée.
const POMPON_HOME: Vector3 = Vector3(-1.4, 0.0, -7.4)
## Combien de pas derrière le facteur il trotte, et à quelle distance de la porte il s'arrête.
const POMPON_DOOR_DISTANCE: float = 1.0
const BUBBLE_FONT: int = 34
const BUBBLE_WIDTH: float = 640.0
const PARCELS_AT_THE_POST: Vector3 = Vector3(1.2, 0.0, 3.0)
const REACH_OF_THE_PARCELS: float = 1.3
const SECONDS_TO_PICK_UP: float = 0.7
const ADDRESS_DISTANCE: float = 1.5
const ADDRESS_FOV: float = 27.0
const ADDRESS_FROM_ABOVE: float = 0.35
const ADDRESS_TURNS: Array[float] = [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3, PI]
const SIGN_WITHIN_REACH: float = 6.0
const LISTENING_RADIUS: float = 4.0
const ON_THE_CAP: float = 1.4
const ON_TOP_OF_THE_BOARD: float = 2.1
const ANSWER_SECONDS: float = 9.0
const STEP_BACK: float = 1.0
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
var waits_on_the_title: bool = false
## Les habitants du village (data/characters/), par id.
var characters: Dictionary = {}
var phase: Phase = Phase.IDLE
## Attend la fin d'une phrase de l'accueil (`stage` : `greeting`, `job`, `move`, `move_ok`, `short`…).
## Par défaut la fin de sa lecture ; les tests et les aperçus le remplacent (un aperçu s'y arrête).
var opening_pace: Callable = _pace_by_speech
## La phrase de l'accueil dite en ce moment, `&""` hors accueil.
var opening_stage: StringName = &""
var exercise: Exercise = null
## Le lieu à rejoindre (`PostOffice`, `HouseA`…), "" en temps libre.
var target: String = ""

var _doorstep: Doorstep = null
var _welcomer_model: PackedScene
var _controls: ControlsLesson = null
## Le contrôle que l'habitant attend en ce moment : un bouton pressé avant qu'on le demande ne compte pas.
var _curtain: ColorRect
var _awaited_control: StringName = &""
var _doors_already_here: Array[String] = []
var _last_postman_position: Vector3 = Vector3.ZERO
var _standing_still_s: float = 0.0
var _growth_go: String = ""
var _guide: GuideBird
var _voices: VillageVoices
var _parcels_wait_at_the_post: bool = false
var _waiting_parcels: ParcelLoad = null
var _host_at_the_post: PaintedCharacter = null
var _curiosities: VillageCuriosities
var _ways: WalkingWays = null
var _signs: VillageSigns
var _map: VillageMap
var _map_board: Node3D
var _album: PostcardAlbum
var _presentation: WordPresentationCard
var _reveal: PostcardReveal
var _bird_story: String = ""
var _bird_is_telling: bool = false
var _postcard: Node3D
var _postcard_id: String = ""
## Les habitants du village déjà arrivés, par id, et ce que chacun a à dire.
var _villagers: Dictionary = {}
var _talks: Dictionary = {}
var _answer: String = ""
var _answering: Curiosity = null
var _answer_age: float = 0.0
## La fête de la semaine, donnée par le retour : une phrase par invité (VillageParty.toasts) et l'objet notable.
var _party_toasts: Array[Dictionary] = []
var _party_notable_text: String = ""
var _party_decor: PartyDecor = null
var _party_guests: Dictionary = {}
var _party_age: float = 0.0
var _party_talking_to: String = ""
## La leçon de la règle (#340), la phase où elle a été ouverte, et ce qui suit sa fermeture.
var _lesson: LessonCard
var _lesson_from: Phase = Phase.IDLE
var _lesson_then: Callable = Callable()

@onready var _world: Node3D = $Village/WorldView/World/PostOfficeSquare
@onready var _postman: Postman = _world.get_node("Postman") as Postman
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
	_bubble.set_font_size(BUBBLE_FONT)
	_bubble.max_width = BUBBLE_WIDTH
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
	_guide = GuideBird.new()
	_guide.name = "GuideBird"
	_world.add_child(_guide)
	_voices = VillageVoices.new()
	_voices.name = "Voices"
	_voices.bird = _guide
	_voices.bubble = _bubble
	add_child(_voices)
	_make_curiosities()
	refresh_villagers()
	_postman.splashed.connect(_on_postman_splashed)
	refresh_growth()
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"start_ambience")  # oiseaux, et la rivière quand on s'en approche
	if waits_on_the_title:
		_welcomer_model = InhabitantLook.model(characters[WELCOMER])
		_keep_still(true)
	elif autostart:
		begin.call_deferred()


func _exit_tree() -> void:
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"stop_ambience")


## Lance une tournée telle que le jeu la donne : l'accueil au village d'abord, puis la tournée.
func begin(seed: int = -1) -> void:
	_prepare()
	_parcels_wait_at_the_post = await _welcome()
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


## La phrase du cadeau de l'habitant : le vélo, et le nom du bouton de sa sonnette pour l'appareil actif.
func bike_gift_line() -> String:
	return _line_naming_button("bike_gift", &"bell")


func _line_naming_button(line_id: String, action: StringName) -> String:
	return PostmanName.fill(str(lines.get(line_id, "")).replace("{%s}" % action, _button_name(action)))


func _button_name(action: StringName) -> String:
	var hints: Node = get_node_or_null(^"/root/InputHints")
	var device: StringName = hints.get(&"profile") if hints != null else InputHints.KEYBOARD
	return InputHints.glyph_for(device, action)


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


func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


## Ce que l'oiseau bleu raconte en temps libre, perché sur le tableau ; "" quand il n'a rien à dire.
func riddle_text() -> String:
	return _bird_story


func voices() -> VillageVoices:
	return _voices


## L'id de la carte postale cachée en ce moment, "" quand il n'y en a pas.
func hidden_postcard_id() -> String:
	return _postcard_id if _postcard != null else ""


func guide() -> GuideBird:
	return _guide


func curiosities() -> VillageCuriosities:
	return _curiosities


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


func wake() -> void:
	waits_on_the_title = false
	_keep_still(false)


func _keep_still(is_still: bool) -> void:
	_postman.controlled = not is_still
	set_physics_process(not is_still)
	set_process_unhandled_input(not is_still)


func view() -> SubViewport:
	return $Village/WorldView/World


func postman() -> Postman:
	return _postman


## Pompon, le chat du bureau de poste.
func pompon() -> Pompon:
	return _pompon


## `interact` touche ce qui est à portée de main (un banc, une bête, un habitant, un panneau…) ;
## `read_aloud` relit ce qui vient d'être dit, ou les cartes du tableau.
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
	if not is_strolling():
		return
	var answered: bool = false
	if event.is_action_pressed(&"interact"):
		answered = touch_at_hand()
	elif event.is_action_pressed(&"read_aloud"):
		answered = _repeat_the_answer() or read_board() != "" or _read_the_address()
	if answered:
		get_viewport().set_input_as_handled()


func is_strolling() -> bool:
	return phase in [Phase.WALK, Phase.FREE, Phase.LOADING]


func at_hand() -> Curiosity:
	return _curiosities.at_hand(_postman.global_position) if is_strolling() else null


func touch_at_hand() -> bool:
	if _map.is_open():
		toggle_map()
		return true
	if _postman.seated:
		_postman.stand_up()
		return true
	var near: Curiosity = at_hand()
	if near == null:
		return false
	_forget_the_answer()
	var answer: String = near.touch(_postman)
	if near.is_already_written:
		speaker.call(answer)
	else:
		_keep_answer(answer, near)
	return true


func _keep_answer(text: String, from: Curiosity) -> void:
	if text == "":
		return
	if from != null and from.kind == &"passer_by":
		_voices.belong_to("passer_by", from)
	_answer = PostmanName.fill(text)
	_answering = from
	_answer_age = 0.0
	_say(_answer)


func _forget_the_answer() -> void:
	if _answer != "" and _bubble.text == _answer:
		_bubble.visible = false
	if _answer != "":
		_voices.fall_silent()
	_bubble.wash = Palette.OCHRE
	_answer = ""
	_answering = null


func _check_answer(delta: float) -> void:
	_answer_age += delta
	var left_behind: bool = _answering != null and _answering.gap_to(_postman.global_position) > STEP_BACK
	if _answer != "" and (left_behind or _answer_age > ANSWER_SECONDS):
		_forget_the_answer()


func _repeat_the_answer() -> bool:
	if _answer == "" or not _bubble.visible:
		return false
	speaker.call(_answer)
	return true


func _look_at_what_is_at_hand() -> void:
	var shows_the_address: bool = _camera() != null and _camera().is_looking_closely()
	var near: Curiosity = at_hand() if _postman.controlled and not _postman.seated and not shows_the_address else null
	if near == null:
		_postman.character().look_ahead()
	else:
		_postman.character().look_toward(near.global_position)


func _on_postman_splashed() -> void:
	_curiosities.splash_at(_postman.global_position)


func _make_curiosities() -> void:
	_curiosities = VillageCuriosities.new()
	_curiosities.name = "Curiosities"
	_world.add_child(_curiosities)
	_curiosities.build(_world, lines.get("passer_by", []))
	_curiosities.add(Curiosity.of(&"pompon", 0.4).after_the_others().low().reacting(func(_by: Postman) -> void: _pompon.purr()), _pompon)
	_curiosities.add(Curiosity.of(&"map_board", 0.4).reacting(func(_by: Postman) -> void: toggle_map()), _map_board)
	_curiosities.add(Curiosity.of(&"album", 0.8).reacting(func(_by: Postman) -> void: open_album()), _board.get_parent() as Node3D, _board.position)
	_curiosities.add(Curiosity.of(&"lesson", 0.4).reacting(func(_by: Postman) -> void: open_lesson()), _poster)
	for crossing: Node3D in _signs.crossings():
		_curiosities.add(Curiosity.sign_to_read(&"sign", 0.3, _signs.reading_of.bind(crossing)), crossing)
	for village_place: VillagePlace in _village_places():
		_curiosities.add(Curiosity.sign_to_read(&"place", 1.4, village_place.sign_text), village_place)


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
	_album.set_texts(str(lines.get("keepsakes_album", "")), str(lines.get("album_back", "")))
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


func _show_lesson(mode: String, then: Callable) -> void:
	_lesson_from = phase
	_lesson_then = then
	_set_phase(Phase.LESSON)
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_forget_the_answer()
	_bubble.visible = false
	_inhabitant.show_inhabitant(characters.get(RuleLesson.TEACHER, {}))
	_voices.belong_to(RuleLesson.TEACHER, null)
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
	_voices.fall_silent()
	var then: Callable = _lesson_then
	_lesson_then = Callable()
	if then.is_valid():
		then.call()


## Vrai si le facteur est devant le tableau des cartes (jeu libre, et pas devant une porte).
func near_board() -> bool:
	return phase == Phase.FREE and door_near_postman() == "" and _board.is_near(_postman.global_position)


func _physics_process(delta: float) -> void:
	if _map.is_open():
		if near_map_board():
			_map.set_postman(_postman_ground())
		else:
			_map.close()  # s'éloigner du tableau referme la carte
	_update_guide()
	_check_answer(delta)
	_look_at_what_is_at_hand()
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound != null:
		sound.call(&"set_river_gain", AudioMix.river_gain(_postman.global_position))
	for village_place: VillagePlace in _village_places():
		village_place.update_near(_postman.global_position)
	_signs.update_near(_postman.global_position, not phase in [Phase.EXERCISE, Phase.RETURN, Phase.LESSON])
	_greet_the_postman()
	_move_pompon(delta)
	if phase == Phase.WALK:
		_look_away_when_he_walks()
		_track_standing_still(delta)
		_check_arrival()
	elif phase == Phase.LOADING:
		_check_the_waiting_parcels()
	elif phase == Phase.FREE:
		_listen_to_the_bird()
		_check_postcard()  # sans attendre : la lecture de la phrase se fait dans la coroutine
	elif phase == Phase.PARTY:
		_party_age += delta
		_check_party_guests()
	elif phase == Phase.WELCOME and _awaited_control == &"move":
		_controls.observe_position(_postman.global_position)


# --- Pompon ---


func _move_pompon(delta: float) -> void:
	if phase in [Phase.EXERCISE, Phase.RETURN] and target != "":
		_pompon.wait_at(door_of(target), POMPON_DOOR_DISTANCE, delta)
	else:
		_pompon.live_beside(_postman.global_position, delta)


func _make_pompon() -> Pompon:
	var cat := Pompon.new()
	cat.name = "Pompon"
	cat.position = POMPON_HOME
	cat.is_water = (_world as SquareDressing).ground.is_water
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
	_voices.belong_to_the_bird()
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


## Pose dans le village chaque habitant qui a sa place dehors (`spot`). Celui qui n'a pas de maison (`Village`)
## attend que son étape de croissance soit franchie, puis reste pour de bon.
func refresh_villagers() -> void:
	for id: String in characters:
		var data: Dictionary = characters[id]
		if not _villagers.has(id) and data.has("spot") and data.has("speech") and _has_moved_in(data):
			_settle(id, data)


func _has_moved_in(data: Dictionary) -> bool:
	if data["place"] != "Village":
		return true
	var profile: Node = state()
	var unlocked: Array = profile.call(&"unlocked_growth") if profile != null else []
	return _growth_steps(profile).any(func(step: Dictionary) -> bool:
		return step.get("kind", "") == "inhabitant" and step.get("target", "") == data["id"] and unlocked.has(step.get("id", "")))


func _settle(id: String, data: Dictionary) -> void:
	var spot: Array = data["spot"]
	var resident: PaintedCharacter = _make_villager(data, VillageRelief.on_ground(Vector3(float(spot[0]), 0.0, float(spot[1]))))
	_world.add_child(resident)
	Solids.passer_by(resident, RESIDENT_BODY_RADIUS)
	_villagers[id] = resident
	var chat: Array = (data["speech"] as Dictionary).get("chat", [])
	_talks[id] = _curiosities.add(Curiosity.of(&"resident", 0.4).chatting([villager_line(id)] + chat).answering(talk_to.bind(id)), resident)


func _show_resident(id: String, shown: bool) -> void:
	var resident: Node3D = villager(id)
	if resident != null:
		resident.visible = shown
		resident.get_node(^"Body").process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED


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


## Ce que dit un habitant : son bonjour, puis sa demande.
func villager_line(id: String) -> String:
	var speech: Dictionary = (characters.get(id, {}) as Dictionary).get("speech", {})
	return (str(speech.get("greeting", "")) + " " + str(speech.get("request", ""))).strip_edges()


## Ce qu'il répond au facteur qui lui parle : son bonjour, puis une phrase nouvelle à chaque fois ; la première
## rencontre avec le pêcheur donne le vélo.
func talk_to(id: String) -> String:
	_voices.belong_to(id, villager(id))
	_bubble.wash = Color(str((characters.get(id, {}) as Dictionary).get("color", Palette.OCHRE.to_html())))
	var profile: Node = state()
	if profile != null and profile.call(&"bike_due", id):
		profile.call(&"give_bike")
		_refresh_bike()
		return bike_gift_line()
	return (_talks[id] as Curiosity).small_talk.next_line()


func _greet_the_postman() -> void:
	for id: Variant in _villagers:
		var resident: PaintedCharacter = _villagers[id] as PaintedCharacter
		if resident.global_position.distance_to(_postman.global_position) < GREETING_DISTANCE:
			_face_postman(resident)


func _make_villager(data: Dictionary, spot: Vector3) -> PaintedCharacter:
	var inhabitant: PaintedCharacter = PaintedCharacter.named(InhabitantLook.model(data), INHABITANT_HEIGHT)
	inhabitant.name = "Villager_%s" % data["id"]
	inhabitant.position = spot
	return inhabitant


func _face_postman(inhabitant: PaintedCharacter) -> void:
	inhabitant.face(_postman.global_position - inhabitant.global_position)


# --- Accueil : l'habitant, le métier, les contrôles ---


## L'accueil du village, avant la première étape : au tout début, l'habitant se présente, dit le métier du
## facteur puis fait essayer chaque contrôle une fois ; ensuite, une seule phrase de bienvenue. Une tournée
## reprise n'a pas d'accueil. Sans profil, il n'y en a pas non plus. Rend vrai si l'accueil a eu lieu.
func _welcome() -> bool:
	var profile: Node = state()
	if profile == null:
		return false
	if not (profile.call(&"round_resume") as Dictionary).is_empty():
		return false
	_set_phase(Phase.WELCOME)
	_postman.controlled = false
	var host: Dictionary = characters.get(WELCOMER, {})
	_show_resident(WELCOMER, false)
	_say_goodbye_to_the_host()
	var neighbour: PaintedCharacter = _make_villager(host, door_of("PostOffice") + WELCOMER_OFFSET) if not host.is_empty() else null
	if neighbour != null:
		_world.add_child(neighbour)
		neighbour.face_at_once(_postman.global_position - neighbour.global_position)
	_host_at_the_post = neighbour
	_voices.belong_to(WELCOMER, neighbour)
	if bool(profile.get(&"welcome_done")):
		await _tell(&"short", "short_greeting")
	else:
		await _tell(&"greeting", "welcome_greeting")
		await _tell(&"job", "welcome_job")
		await _teach_controls()
		profile.call(&"mark_welcome_done")
		await _tell(&"go", "welcome_go")
	_bubble.visible = false
	_voices.fall_silent()
	opening_stage = &""
	return true


func _say_goodbye_to_the_host() -> void:
	if _host_at_the_post != null:
		_host_at_the_post.queue_free()
		_host_at_the_post = null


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
	_offer_to_read(text)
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
	_forget_the_answer()
	_bubble.visible = false
	_inhabitant.hide_card()
	if _parcels_wait_at_the_post:
		_parcels_wait_at_the_post = false
		_let_the_parcels_wait()
	else:
		_set_out(step)


func _let_the_parcels_wait() -> void:
	_waiting_parcels = ParcelLoad.new()
	_waiting_parcels.name = "WaitingParcels"
	_world.add_child(_waiting_parcels)
	_waiting_parcels.global_position = VillageRelief.on_ground(door_of("PostOffice") + PARCELS_AT_THE_POST)
	_waiting_parcels.fill(_addresses_left())
	_postman.controlled = true
	_set_phase(Phase.LOADING)
	_update_guide()


func waiting_parcels() -> ParcelLoad:
	return _waiting_parcels


func _check_the_waiting_parcels() -> void:
	if _waiting_parcels != null and _flat_distance(_waiting_parcels.global_position) <= REACH_OF_THE_PARCELS:
		_pick_up_the_parcels()


func _pick_up_the_parcels() -> void:
	var pile: ParcelLoad = _waiting_parcels
	_waiting_parcels = null
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_postman.turn_to(pile.global_position)
	_postman.bend_down()
	_play_sfx(&"pickup")
	if fade_seconds > 0.0:
		await get_tree().create_timer(SECONDS_TO_PICK_UP).timeout
	pile.queue_free()
	_set_out(director.call(&"current_step"))


func _addresses_left() -> Array[PackedStringArray]:
	var addresses: Array[PackedStringArray] = []
	for step: Dictionary in director.call(&"steps_left"):
		if step["kind"] != RoundBuilder.KIND_RETURN:
			addresses.append(_address_of(str(step["place"])))
	return addresses


func _address_of(place: String) -> PackedStringArray:
	var who: Dictionary = characters.get(ContextPicker.character_of(place, characters), {})
	var place_name: String = str((lines.get("places", {}) as Dictionary).get(place, place))
	return PackedStringArray([place_name]) if who.is_empty() else PackedStringArray([str(who["name"]), place_name])


func _set_out(step: Dictionary) -> void:
	_postman.parcels().fill(_addresses_left())
	_set_phase(Phase.WALK)
	_postman.controlled = true
	_refresh_bike()
	_ways = WalkingWays.new(_world.get_world_3d(), _postman, (_world as SquareDressing).ground.is_water)
	_update_guide()
	_doors_already_here = doors_near_postman()
	_last_postman_position = _postman.global_position
	_standing_still_s = 0.0
	if step["kind"] != RoundBuilder.KIND_RETURN:
		_offer_to_read(_postman.parcels().top().spoken_address())
		_show_the_address()
	_check_arrival()


func _show_the_address() -> void:
	var camera: GuidedCamera = _camera()
	var parcel: AddressedParcel = _postman.parcels().top()
	if fade_seconds <= 0.0 or camera == null or parcel == null or _postman.swimming:
		return
	_postman.on_bike = false
	var toward_us: Vector3 = (camera.global_position - _postman.global_position) * Vector3(1.0, 0.0, 1.0)
	toward_us = toward_us.normalized()
	var held: Vector3 = ParcelLoad.AGAINST_THE_BELLY
	var parcel_height: Vector3 = Vector3.UP * (held.y + parcel.position.y + parcel.size.y)
	for turn: float in ADDRESS_TURNS:
		var facing: Vector3 = toward_us.rotated(Vector3.UP, turn)
		var tag: Vector3 = _postman.global_position + facing * held.z + parcel_height
		var eye: Vector3 = tag + facing * ADDRESS_DISTANCE + Vector3.UP * ADDRESS_FROM_ABOVE
		if camera.could_look_closely_from(eye, tag):
			_postman.character().face(facing)
			camera.look_closely(Transform3D(Basis.looking_at(tag - eye), eye), ADDRESS_FOV)
			return


func _look_away_when_he_walks() -> void:
	var camera: GuidedCamera = _camera()
	if camera != null and camera.is_looking_closely() and _postman.walk_direction != Vector3.ZERO:
		camera.look_away()
		_refresh_bike()


func _read_the_address() -> bool:
	var parcel: AddressedParcel = _postman.parcels().top()
	if parcel == null or _is_reading_a_sign_close_by():
		return false
	_show_the_address()
	speaker.call(parcel.spoken_address())
	return true


func _is_reading_a_sign_close_by() -> bool:
	var camera: GuidedCamera = _camera()
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader == null or (camera != null and camera.is_looking_closely()):
		return false
	var aimed: Node3D = reader.call(&"pick_target") as Node3D
	return aimed != null and _flat_distance(aimed.global_position) < SIGN_WITHIN_REACH


func _camera() -> GuidedCamera:
	return _world.get_node_or_null(^"Camera") as GuidedCamera


func _flat_distance(spot: Vector3) -> float:
	return Vector2(spot.x - _postman.global_position.x, spot.z - _postman.global_position.z).length()


## L'oiseau bleu sait lire et connaît le chemin. En marche, il vole à quelques pas devant le facteur, puis se
## pose sur l'enseigne de la bonne porte ; à la Poste il attend sur les colis ; en temps libre il raconte sa
## devinette, posé sur le tableau ; dès qu'on lui demande de lire, il est sur la casquette du facteur.
func _update_guide() -> void:
	var here: Vector3 = _postman.global_position
	if phase == Phase.WALK and target != "":
		if _flat_distance(door_of(target)) <= PERCH_DISTANCE:
			_guide.perch(_signs.perch_over(target), here)
		else:
			_guide.lead(here, _ways.heading(here, door_of(target)))
	elif phase == Phase.LOADING and _waiting_parcels != null:
		var top: AddressedParcel = _waiting_parcels.top()
		_guide.perch(top.global_position + Vector3.UP * top.size.y, here)
	elif _doorstep != null and _doorstep.is_a_stage:
		_guide.perch(_doorstep.to_global(Doorstep.TOP_OF_THE_EASEL), _camera().global_position)
	elif phase in [Phase.EXERCISE, Phase.RETURN, Phase.LESSON] or _voices.is_the_bird_reading() and not _bird_is_telling:
		_guide.perch(here + Vector3.UP * ON_THE_CAP, _camera().global_position)
	elif phase == Phase.FREE and _bird_story != "":
		_guide.perch(_bird_stage(), here)
	else:
		_guide.visible = false


func _bird_stage() -> Vector3:
	return _board.global_position + Vector3.UP * ON_TOP_OF_THE_BOARD


func _listen_to_the_bird() -> void:
	var earshot: float = LISTENING_RADIUS + (STEP_BACK if _bird_is_telling else 0.0)
	var is_close: bool = _bird_story != "" and not _map.is_open() and _flat_distance(_bird_stage()) < earshot
	if is_close == _bird_is_telling:
		return
	_bird_is_telling = is_close
	if is_close:
		_forget_the_answer()
		_voices.belong_to_the_bird()
		_say(_bird_story)
	elif _bubble.text == _bird_story:
		_bubble.visible = false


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
	_guide.call_back(_postman.global_position)


func _arrive() -> void:
	_postman.on_bike = false
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_postman.stand_up()
	if _camera() != null:
		_camera().look_away()
	_forget_the_answer()
	_bubble.visible = false
	var step: Dictionary = director.call(&"current_step")
	if step["kind"] == RoundBuilder.KIND_RETURN:
		_set_phase(Phase.RETURN)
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
	await _enter_place(str(step["place"]))
	await _greet(step.get("context", {}))
	_bubble.visible = false
	await _present_words(step)
	# Le fond papier sert à un exercice sans décor et à la lettre dictée, dont la
	# page prend l'écran moins la carte de l'habitant : le décor la rendrait illisible, le cadre du lieu la réduirait.
	var letter_page: bool = step["kind"] == RoundBuilder.KIND_BIG
	_backdrop.visible = _doorstep == null or letter_page
	if letter_page:
		_inhabitant.show_inhabitant(characters.get(ContextPicker.character_of(str(step["place"]), characters), {}))
		ExerciseFrame.anchor_to(_host, ExerciseFrame.LETTER_PAGE)
	_host.add_child(exercise)
	if _doorstep != null:
		ExerciseFrame.fit_layers(exercise, ExerciseFrame.frame_of(str(step["kind"]), exercise))
		_doorstep.become_a_stage(exercise.performs_on(_doorstep))
	exercise.item_missed.connect(func(_item_id: String) -> void: _react_to_a_miss())
	exercise.item_succeeded.connect(func(_item_id: String) -> void: _react_to_a_success())
	exercise.finished.connect(_on_exercise_finished, CONNECT_ONE_SHOT)
	exercise_opened.emit(exercise)
	exercise.start(step["request"])
	if _doorstep != null and not letter_page:
		ExerciseFrame.fit_page(exercise, _host)


func _react_to_a_miss() -> void:
	if _pompon.is_keeping_company():
		_pompon.tilt_head()
	_inhabitant.wobble()
	if _doorstep != null:
		_doorstep.resident.wobble()


func _react_to_a_success() -> void:
	_inhabitant.celebrate()
	if _doorstep != null:
		_doorstep.resident.hop()


## Chaque mot que l'étape fait paraître pour la première fois de la semaine est présenté (#344) : sa carte
## est lue à voix haute, et l'enfant la ferme quand il a fini de la lire.
func _present_words(step: Dictionary) -> void:
	for presentation: Dictionary in director.call(&"presentations_due", step):
		var spoken: String = WordPresentation.spoken(presentation)
		_offer_to_read(spoken)
		_presentation.show_word(presentation, str(lines.get("continue", "")))
		speaker.call(spoken)
		await _presentation.closed


## La carte qui présente un mot de la semaine.
func word_presentation() -> WordPresentationCard:
	return _presentation


## Le pas de porte où se joue la livraison en cours, ou null (le tri au bureau de poste n'en a pas).
func doorstep() -> Doorstep:
	return _doorstep


func _enter_place(building_id: String) -> void:
	if building_id == "PostOffice":
		return
	await _fade_curtain(1.0)
	_doorstep = Doorstep.of(_world.find_child(building_id, true, false) as Building)
	_world.add_child(_doorstep)
	var id: String = ContextPicker.character_of(building_id, characters)
	_say_goodbye_to_the_host()
	_show_resident(WELCOMER, true)
	_show_resident(id, false)
	_doorstep.welcome(_make_villager(characters[id], Vector3.ZERO), _postman)
	_voices.belong_to(id, _doorstep.resident)
	_signs.make_room_for(_doorstep, building_id)
	ExerciseFrame.anchor_to(_host, Doorstep.EXERCISE_FRAME)
	var camera: GuidedCamera = _camera()
	if camera != null:
		camera.enter_set(_doorstep.shot(), Doorstep.FOV)
	await _fade_curtain(0.0)


## Le rideau de papier passe à l'opacité `opacity` en `fade_seconds` ; sans durée, il y est d'un coup.
func _fade_curtain(opacity: float) -> void:
	if fade_seconds <= 0.0:
		_curtain.modulate.a = opacity
		return
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, "modulate:a", opacity, fade_seconds)
	await fade.finished


func _leave_place() -> void:
	_backdrop.visible = false
	ExerciseFrame.anchor_to(_host, Rect2(0, 0, 1, 1))
	var camera: GuidedCamera = _camera()
	if camera != null:
		camera.leave_set()
	_voices.fall_silent()
	if _doorstep != null:
		for id: String in characters:
			_show_resident(id, true)
		_doorstep.say_goodbye()
		_signs.bring_back()
		_doorstep.queue_free()
		_doorstep = null


func _on_exercise_finished(results: Array[ExerciseResult]) -> void:
	# Différé : `finished` part du milieu de l'exercice, qui finit de jouer sa réplique.
	_close_exercise.call_deferred(results)


## L'habitant ouvre la porte et salue le facteur (une phrase de 10 mots au plus, dite de sa voix) avant que
## l'exercice ne commence. Sans contexte, il est là sans saluer ; au bureau de poste (le tri), personne.
func _greet(context: Dictionary) -> void:
	var greeting: String = str((context.get("lines", {}) as Dictionary).get("greeting", ""))
	if greeting == "":
		return
	_offer_to_read(greeting)
	_say(greeting)
	if wait_for_speech:
		await _wait_speech()


func _close_exercise(results: Array[ExerciseResult]) -> void:
	await _wait_speech()
	_inhabitant.hide_card()
	_backdrop.visible = false
	if exercise != null:
		exercise.queue_free()
		exercise = null
	await _hand_over_the_parcel()
	var in_place: bool = _doorstep != null
	if in_place:
		await _fade_curtain(1.0)
	_leave_place()
	if in_place:
		await _fade_curtain(0.0)
	if _pompon.is_keeping_company() and results.any(func(result: ExerciseResult) -> bool: return result.success):
		_pompon.purr()
	var step: Dictionary = director.call(&"current_step")
	if step.get("kind", "") in [RoundBuilder.KIND_DELIVERY, RoundBuilder.KIND_BIG]:
		var profile: Node = state()
		if profile != null:
			profile.call(&"record_place", str(step.get("place", "")))
	director.call(&"complete_step", results)


func _hand_over_the_parcel() -> void:
	var carried: ParcelLoad = _postman.parcels()
	if carried.is_empty():
		return
	_play_sfx(&"delivered")
	if _doorstep == null or fade_seconds <= 0.0:
		carried.drop_the_top()
		return
	if _doorstep.is_a_stage:
		await _fade_curtain(1.0)
		_doorstep.gather_beside_the_easel()
		await _fade_curtain(0.0)
	await carried.hand_over(_doorstep.resident, Doorstep.RECEIVED)
	_doorstep.resident.hop()
	if carried.is_empty():
		await _hear_the_farewell()
	else:
		await get_tree().create_timer(PaintedCharacter.HOP_SECONDS * 6.0).timeout


func _hear_the_farewell() -> void:
	var id: String = ContextPicker.character_of(target, characters)
	var farewell: String = str((characters.get(id, {}) as Dictionary).get("farewell", ""))
	_offer_to_read(farewell)
	_say(farewell)
	await _pace_by_speech(&"farewell")
	_bubble.visible = false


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
		_show_resident(str(id), false)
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
	_voices.belong_to(WELCOMER, party_guest(WELCOMER))
	_offer_to_read(party_instruction())
	_keep_answer(party_instruction(), null)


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
	_forget_the_answer()
	_voices.fall_silent()
	_bubble.visible = false
	for id: Variant in _villagers:
		_show_resident(str(id), true)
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
	var nearest_distance: float = GUEST_RADIUS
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
	_voices.belong_to(near, party_guest(near))
	_say(party_line(near))


func _begin_free_time() -> void:
	_set_phase(Phase.FREE)
	_postman.controlled = true
	_refresh_bike()
	_show_next_postcard()


## Une fois le vélo donné, le facteur l'enfourche entre deux portes ; devant une porte, il en descend.
func _refresh_bike() -> void:
	var profile: Node = state()
	_postman.on_bike = profile != null and bool(profile.get(&"bike_given")) and phase != Phase.EXERCISE and phase != Phase.RETURN


# --- Jeu libre : la carte postale cachée ---


## Pose la prochaine carte dans le village ; l'oiseau bleu en connaît la devinette, et la nouveauté du village
## s'il y en a une. Sans carte ni nouveauté, il n'a rien à raconter.
func _show_next_postcard() -> void:
	_clear_postcard()
	var profile: Node = state()
	var card: Dictionary = profile.call(&"next_postcard") if profile != null else {}
	if not card.is_empty():
		_postcard_id = str(card.get("id", ""))
		var at: Array = card.get("position", [0, 0])
		_postcard = _make_postcard()
		_world.add_child(_postcard)
		_postcard.global_position = VillageRelief.on_ground(Vector3(float(at[0]), 0.35, float(at[1])))
	_bird_story = (_growth_go + " " + str(card.get("riddle", ""))).strip_edges()
	_growth_go = ""
	_bird_is_telling = false
	_offer_to_read(_bird_story)
	_update_guide()
	if _bird_story != "":
		_guide.call_back(_postman.global_position)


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
	_bird_story = ""
	_voices.belong_to_the_bird()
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
	for kind: StringName in [&"map_board", &"album"]:
		for board: Curiosity in _curiosities.of_kind(kind):
			board.is_open = value == Phase.FREE
	phase_changed.emit(value)


func _buildings() -> Array[Building]:
	var out: Array[Building] = []
	for node: Node in _world.find_children("*", "", true, false):
		if node is Building:
			out.append(node as Building)
	return out


func _offer_to_read(text: String) -> void:
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)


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
		["River", Vector2(0.07, 0.56), Vector2(0.33, 0.0), 0.12, Palette.RIVER_BLUE],
		["Street", Vector2(0.8, 0.05), Vector2(0.0, 0.04), 0.0, Palette.OCHRE],
		["Garden", Vector2(0.2, 0.14), Vector2(-0.2, -0.13), 0.0, Palette.LINDEN],
		["House0", Vector2(0.09, 0.08), Vector2(-0.35, -0.16), 0.0, Palette.TERRACOTTA],
		["House1", Vector2(0.09, 0.08), Vector2(-0.24, 0.13), 0.0, Palette.TERRACOTTA],
		["House2", Vector2(0.09, 0.08), Vector2(0.1, 0.13), 0.0, Palette.TERRACOTTA],
	]
	for spec: Array in drawing:
		var mark_size: Vector2 = spec[1]
		var at: Vector2 = spec[2]
		var mark: MeshInstance3D = NoticeBoard.part(String(spec[0]), Vector3(mark_size.x, mark_size.y, 0.01), spec[4] as Color)
		mark.position = face + Vector3(at.x, at.y, 0.025)
		mark.rotation.z = float(spec[3])
		root.add_child(mark)
	_world.get_node("PostOffice").add_child(root)
	_plant_in_the_ground(root)
	return root


func _make_board() -> PostcardBoard:
	var board := PostcardBoard.new()
	board.name = "PostcardBoard"
	board.position = BOARD_POSITION
	_world.get_node("PostOffice").add_child(board)
	_plant_in_the_ground(board)
	return board


func _plant_in_the_ground(board: Node3D) -> void:
	board.global_position.y = VillageRelief.height_at(Vector2(board.global_position.x, board.global_position.z))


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


func _play_sfx(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
