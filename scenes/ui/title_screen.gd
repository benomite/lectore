class_name TitleScreen
extends Control
## L'écran-titre (docs/01 « Contrôles ») : le bureau de poste en aquarelle et un gros bouton
## « Partir en tournée ». L'enfant lance et quitte seul, manette en main : le bouton d'action
## suffit pour partir ; le bas de l'écran offre « Quitter » ; l'entrée de l'espace parent est
## petite et discrète. Chaque bouton est un WordLabel : le bouton de lecture le lit.

signal start_requested
signal quit_requested
signal parent_requested
signal map_requested
signal album_requested

const LINES_PATH: String = "res://data/round.json"
const START_FONT_SIZE: int = 84
const SMALL_FONT_SIZE: int = 28

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Dire le bouton de départ à l'ouverture (les tests s'en passent).
var greet: bool = true

@onready var _start: WordLabel = %Start
@onready var _quit: WordLabel = %Quit
@onready var _parent: WordLabel = %Parent
@onready var _map: WordLabel = %Map
@onready var _album: WordLabel = %Album


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	var lines: Dictionary = data.get("lines", {}) if data is Dictionary else {}
	_start.text = str(lines.get("title_start", ""))
	_quit.text = str(lines.get("title_quit", ""))
	_parent.text = str(lines.get("title_parent", ""))
	_map.text = str(lines.get("title_map", ""))
	_map.get_node("Text").add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	_album.text = str(lines.get("title_album", ""))
	_album.get_node("Text").add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	_start.get_node("Text").add_theme_font_size_override("font_size", START_FONT_SIZE)
	_quit.get_node("Text").add_theme_font_size_override("font_size", SMALL_FONT_SIZE * 2)
	_parent.get_node("Text").add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	_parent.modulate = Color(1, 1, 1, 0.6)
	for button: WordLabel in [_start, _quit, _parent, _album, _map]:
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	_album.gui_input.connect(_on_button_input.bind(album_requested))
	_start.gui_input.connect(_on_button_input.bind(start_requested))
	_quit.gui_input.connect(_on_button_input.bind(quit_requested))
	_parent.gui_input.connect(_on_button_input.bind(parent_requested))
	_start.focus_neighbor_bottom = _start.get_path_to(_quit)
	_quit.focus_neighbor_top = _quit.get_path_to(_start)
	_map.gui_input.connect(_on_button_input.bind(map_requested))
	_quit.focus_neighbor_bottom = _quit.get_path_to(_album)
	_album.focus_neighbor_top = _album.get_path_to(_quit)
	_album.focus_neighbor_bottom = _album.get_path_to(_map)
	_map.focus_neighbor_top = _map.get_path_to(_album)
	_map.focus_neighbor_bottom = _map.get_path_to(_parent)
	_parent.focus_neighbor_top = _parent.get_path_to(_map)


## Montre l'écran : le bouton de départ a le focus, et le bouton de lecture le relit.
func open() -> void:
	visible = true
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", _start.text)
	if is_inside_tree():
		_start.grab_focus()
	if greet:
		speaker.call(_start.text)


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
