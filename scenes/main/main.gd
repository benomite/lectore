class_name Main
extends Node
## Le jeu : l'écran-titre, puis la tournée du jour. « Partir en tournée » la lance ; « Quitter » (au
## titre) ferme le jeu. Aucun bouton ne sort d'une tournée en cours (invariant n°8 : trois boutons).
## Une tournée interrompue (jeu fermé en route) n'entre pas dans l'historique : à la relance, la
## semaine reprend là où elle en était (SessionDirector tire le rôle de la tournée du nombre de tournées jouées).
## Elle porte aussi l'accès à l'espace parent (docs/06) : le petit lien du titre ou la touche F10
## ouvre le réglage du son ; F10 ou Échap le referme.

signal parent_requested

const AUDIO_SETTINGS: PackedScene = preload("res://scenes/parent/audio_settings.tscn")
const PARENT_KEY: Key = KEY_F10
const ROUND_SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const SUIVI_SCENE: PackedScene = preload("res://scenes/parent/suivi_screen.tscn")
const VILLAGE_WORLD: PackedScene = preload("res://scenes/world/test_village_world.tscn")
const PARENT_SPACE_SCENE: PackedScene = preload("res://scenes/parent/parent_space.tscn")

## Lancer vraiment la tournée à l'ouverture de sa scène (les tests s'en passent).
var autostart_round: bool = true
## Ferme le jeu ; les tests le remplacent.
var quitter: Callable = _quit_game

var round_scene: RoundScene = null
## Le profil dont la carte lit les lieux livrés ; par défaut l'autoload GameState (les tests le remplacent).
var game_state: Node = null
## La carte du village ouverte depuis le titre (créée à la première demande).
var village_map: VillageMap = null
## L'écran parent « Suivi » (créé à la première demande, ouvert depuis l'espace parent).
var suivi_screen: SuiviScreen = null
## Le réglage du son ouvert (touche F10), ou null.
var parent_panel: CanvasLayer = null
## L'espace parent, tant qu'il est ouvert par-dessus l'écran-titre (derrière son petit verrou).
var parent_space: ParentSpace = null

@onready var _title: TitleScreen = %Title


func _ready() -> void:
	_title.start_requested.connect(start_round)
	_title.quit_requested.connect(func() -> void: quitter.call())
	_title.parent_requested.connect(open_parent_space)
	_title.map_requested.connect(open_map)
	_title.album_requested.connect(open_album)
	_title.open()


func title() -> TitleScreen:
	return _title


## L'album des cartes postales, ouvert depuis le titre ; « Retour » ramène au titre.
var album: PostcardAlbum = null
## Le profil dont l'album lit les cartes trouvées ; par défaut l'autoload GameState (les tests le remplacent).
var game_state: Node = null


## Ouvre l'album depuis le titre.
func open_album() -> void:
	if album != null or round_scene != null:
		return
	var profile: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TitleScreen.LINES_PATH))
	var lines: Dictionary = data.get("lines", {}) if data is Dictionary else {}
	album = PostcardAlbum.new()
	album.name = "Album"
	album.closed.connect(close_album)
	add_child(album)
	album.set_texts(str(lines.get("title_album", "")), str(lines.get("album_back", "")))
	_title.visible = false
	var found: Array = profile.get(&"postcards_found") if profile != null else []
	var cards: Array = profile.call(&"postcards") if profile != null else []
	album.open(found, cards)


func close_album() -> void:
	if album == null:
		return
	remove_child(album)
	album.queue_free()
	album = null
	_title.open()


## Quitte le titre pour la tournée du jour.
func start_round() -> void:
	if round_scene != null:
		return
	_title.visible = false
	round_scene = ROUND_SCENE.instantiate() as RoundScene
	round_scene.autostart = autostart_round
	add_child(round_scene)


## « La carte du village », depuis le titre : les lieux livrés, sans flèche de facteur ;
## `interact` ou `cancel` ramène au titre.
func open_map() -> void:
	if (village_map != null and village_map.is_open()) or round_scene != null or parent_space != null:
		return
	if village_map == null:
		village_map = _make_map()
	var state: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	var known: Array[String] = ["PostOffice"]
	if state != null:
		known = state.call(&"known_places")
	_title.visible = false
	village_map.open(known, Vector2.ZERO)


func close_map() -> void:
	_title.open()


func _make_map() -> VillageMap:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TitleScreen.LINES_PATH))
	var lines: Dictionary = data.get("lines", {}) if data is Dictionary else {}
	var map := VillageMap.new()
	map.name = "Map"
	map.show_postman = false
	map.names = lines.get("places", {})
	var world: Node = VILLAGE_WORLD.instantiate()
	map.places = VillageMap.places_of(world)
	world.free()
	map.closed.connect(close_map)
	add_child(map)
	return map


func is_parent_open() -> bool:
	return parent_panel != null


func toggle_parent() -> void:
	if parent_panel != null:
		parent_panel.queue_free()
		parent_panel = null
		return
	parent_panel = CanvasLayer.new()
	parent_panel.layer = 50
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	frame.add_child(margin)
	margin.add_child(AUDIO_SETTINGS.instantiate())
	parent_panel.add_child(frame)
	add_child(parent_panel)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == PARENT_KEY or (key.physical_keycode == KEY_ESCAPE and is_parent_open()):
		toggle_parent()
		get_viewport().set_input_as_handled()


## Ouvre l'espace parent depuis le titre ; « Retour » ramène au titre.
func open_parent_space() -> void:
	if parent_space != null or round_scene != null:
		return
	parent_requested.emit()
	_title.visible = false
	parent_space = PARENT_SPACE_SCENE.instantiate() as ParentSpace
	parent_space.closed.connect(close_parent_space)
	parent_space.suivi_requested.connect(open_suivi)
	add_child(parent_space)


## « Suivi » : depuis l'espace parent ; « Retour » ramène à l'espace parent.
func open_suivi() -> void:
	if parent_space == null:
		return
	if suivi_screen == null:
		suivi_screen = SUIVI_SCENE.instantiate() as SuiviScreen
		suivi_screen.back_requested.connect(close_suivi)
		add_child(suivi_screen)
	parent_space.visible = false
	suivi_screen.open()


func close_suivi() -> void:
	if suivi_screen != null:
		suivi_screen.visible = false
	if parent_space != null:
		parent_space.visible = true


func close_parent_space() -> void:
	if parent_space == null:
		return
	if suivi_screen != null:
		suivi_screen.visible = false
	remove_child(parent_space)
	parent_space.queue_free()
	parent_space = null
	_title.open()


func _quit_game() -> void:
	get_tree().quit()
