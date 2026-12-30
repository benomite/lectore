class_name TitleScreen
extends Control
## L'écran-titre (docs/01 « Contrôles ») : le nom du jeu sur la vraie place du village en aquarelle,
## un gros bouton « Aller au moulin », « Partir en tournée » et, dessous, « La carte du village », « Mes cartes »,
## « Mes timbres » et « Quitter » d'une même taille. L'entrée de l'espace parent est plus petite, dans le coin.
## Chaque texte est un WordLabel : le bouton de lecture le lit.

signal mill_requested
signal start_requested
signal quit_requested
signal parent_requested
signal map_requested
signal album_requested
signal stamps_requested

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const LINES_PATH: String = "res://data/round.json"
const NAME_FONT_SIZE: int = 110
const MILL_FONT_SIZE: int = 84
const START_FONT_SIZE: int = 60
const MENU_FONT_SIZE: int = 44
const PARENT_FONT_SIZE: int = 30

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Dire le bouton de départ à l'ouverture (les tests s'en passent).
var greet: bool = true

var _village: Control = null

@onready var _name: WordLabel = %Name
@onready var _mill: WordLabel = %Mill
@onready var _start: WordLabel = %Start
@onready var _quit: WordLabel = %Quit
@onready var _parent: WordLabel = %Parent
@onready var _map: WordLabel = %Map
@onready var _album: WordLabel = %Album
@onready var _stamps: WordLabel = %Stamps


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	var lines: Dictionary = data.get("lines", {}) if data is Dictionary else {}
	_name.text = str(lines.get("title_name", ""))
	_mill.text = str(lines.get("title_mill", ""))
	_start.text = str(lines.get("title_start", ""))
	_quit.text = str(lines.get("title_quit", ""))
	_parent.text = str(lines.get("title_parent", ""))
	_map.text = str(lines.get("title_map", ""))
	_album.text = str(lines.get("title_album", ""))
	_stamps.text = str(lines.get("title_stamps", ""))
	_name.set_font_size(NAME_FONT_SIZE)
	_mill.set_font_size(MILL_FONT_SIZE)
	_start.set_font_size(START_FONT_SIZE)
	for button: WordLabel in [_quit, _map, _album, _stamps]:
		button.set_font_size(MENU_FONT_SIZE)
	_parent.set_font_size(PARENT_FONT_SIZE)
	for button: WordLabel in [_name, _mill, _start, _quit, _parent, _album, _map, _stamps]:
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	_album.gui_input.connect(_on_button_input.bind(album_requested))
	_stamps.gui_input.connect(_on_button_input.bind(stamps_requested))
	_mill.gui_input.connect(_on_button_input.bind(mill_requested))
	_start.gui_input.connect(_on_button_input.bind(start_requested))
	_quit.gui_input.connect(_on_button_input.bind(quit_requested))
	_parent.gui_input.connect(_on_button_input.bind(parent_requested))
	_map.gui_input.connect(_on_button_input.bind(map_requested))
	_link_focus()
	visibility_changed.connect(_sync_village)
	_sync_village()


func _link_focus() -> void:
	_name.focus_neighbor_bottom = _name.get_path_to(_mill)
	_mill.focus_neighbor_top = _mill.get_path_to(_name)
	_mill.focus_neighbor_bottom = _mill.get_path_to(_start)
	_start.focus_neighbor_top = _start.get_path_to(_mill)
	_start.focus_neighbor_bottom = _start.get_path_to(_map)
	_map.focus_neighbor_top = _map.get_path_to(_start)
	_album.focus_neighbor_top = _album.get_path_to(_start)
	_quit.focus_neighbor_top = _quit.get_path_to(_start)
	_map.focus_neighbor_right = _map.get_path_to(_album)
	_album.focus_neighbor_left = _album.get_path_to(_map)
	_album.focus_neighbor_right = _album.get_path_to(_stamps)
	_stamps.focus_neighbor_left = _stamps.get_path_to(_album)
	_stamps.focus_neighbor_top = _stamps.get_path_to(_start)
	_stamps.focus_neighbor_right = _stamps.get_path_to(_quit)
	_quit.focus_neighbor_left = _quit.get_path_to(_stamps)
	for button: WordLabel in [_map, _album, _stamps, _quit]:
		button.focus_neighbor_bottom = button.get_path_to(_parent)
	_parent.focus_neighbor_top = _parent.get_path_to(_map)


## Le village du fond n'existe que tant que le titre est montré : une tournée a son propre village.
func _sync_village() -> void:
	if is_visible_in_tree() and _village == null:
		_village = VILLAGE.instantiate() as Control
		add_child(_village)
		move_child(_village, 0)
		_still_village(_village)
	elif not is_visible_in_tree() and _village != null:
		remove_child(_village)
		_village.queue_free()
		_village = null


## Le village du fond est une image vivante, sans facteur à piloter ni clic à prendre.
func _still_village(village: Control) -> void:
	var postman: Postman = village.get_node("WorldView/World/PostOfficeSquare/Postman") as Postman
	postman.controlled = false
	(village.get_node("WorldView") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func village() -> Control:
	return _village


## Montre l'écran : le bouton du moulin a le focus, et le bouton de lecture le relit.
func open() -> void:
	visible = true
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", _mill.text)
	if is_inside_tree():
		_mill.grab_focus()
	if greet:
		speaker.call(_mill.text)


func name_label() -> WordLabel:
	return _name


func mill_button() -> WordLabel:
	return _mill


func start_button() -> WordLabel:
	return _start


func quit_button() -> WordLabel:
	return _quit


func parent_button() -> WordLabel:
	return _parent


func map_button() -> WordLabel:
	return _map


func album_button() -> WordLabel:
	return _album


func stamps_button() -> WordLabel:
	return _stamps


func _on_button_input(event: InputEvent, pressed_signal: Signal) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		accept_event()
		pressed_signal.emit()


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
