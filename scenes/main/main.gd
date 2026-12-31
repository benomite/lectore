class_name Main
extends Node

signal parent_requested

const AUDIO_SETTINGS: PackedScene = preload("res://scenes/parent/audio_settings.tscn")
const PARENT_KEY: Key = KEY_F10
const PAUSE_CARD: PackedScene = preload("res://scenes/ui/pause_card.tscn")
const ROUND_SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const MILL_SCENE: PackedScene = preload("res://scenes/mill/mill.tscn")
const SUIVI_SCENE: PackedScene = preload("res://scenes/parent/suivi_screen.tscn")
const PARENT_SPACE_SCENE: PackedScene = preload("res://scenes/parent/parent_space.tscn")
const FRAMES_TO_PAINT_BOTH_PLACES: int = 4

var autostart_round: bool = true
var quitter: Callable = _quit_game
var game_state: Node = null
var escape_held: Callable = func() -> bool: return Input.is_physical_key_pressed(KEY_ESCAPE)

var round_scene: RoundScene = null
var mill_scene: MillScene = null
var suivi_screen: SuiviScreen = null
var parent_panel: CanvasLayer = null
var parent_space: ParentSpace = null
var pause_card: PauseCard = null
var keepsakes: Keepsakes = null

var _mill_ahead: MillScene = null
var _village_ahead: RoundScene = null
var _escape_hold: LongPress = LongPress.new()

@onready var _title: TitleScreen = %Title


func _ready() -> void:
	_title.mill_requested.connect(go_to_the_mill)
	_title.village_requested.connect(start_round)
	_title.quit_requested.connect(func() -> void: quitter.call())
	_title.parent_requested.connect(open_parent_space)
	_title.stepped_aside.connect(_begin_the_round)
	_prepare_the_mill()
	_prepare_the_village()
	_hang_both_places()
	await _paint_both_places_under_the_blank_sheet()
	if not is_playing() and parent_space == null:
		_title.open()


func title() -> TitleScreen:
	return _title


func is_playing() -> bool:
	return round_scene != null or mill_scene != null


func start_round() -> void:
	if is_playing():
		return
	round_scene = _village_ahead
	_village_ahead = null
	round_scene.wake()
	_title.open_onto_the_village()


func go_to_the_mill() -> void:
	if is_playing():
		return
	mill_scene = _mill_ahead
	_mill_ahead = null
	mill_scene.wake()
	_title.open_onto_the_mill()


func _begin_the_round() -> void:
	if round_scene != null and autostart_round:
		round_scene.begin()


func _prepare_the_mill() -> void:
	_mill_ahead = MILL_SCENE.instantiate() as MillScene
	_mill_ahead.waits_on_the_title = true
	_mill_ahead.pause_requested.connect(open_pause)
	_mill_ahead.left.connect(back_to_title)
	_put_behind_the_title(_mill_ahead)


func _prepare_the_village() -> void:
	_village_ahead = ROUND_SCENE.instantiate() as RoundScene
	_village_ahead.waits_on_the_title = true
	_put_behind_the_title(_village_ahead)


func _put_behind_the_title(place: Control) -> void:
	add_child(place)
	move_child(place, 0)


func _hang_both_places() -> void:
	_title.hang(LivingPainting.of(_mill_ahead, _mill_ahead.view()), LivingPainting.of(_village_ahead, _village_ahead.view()))


func _paint_both_places_under_the_blank_sheet() -> void:
	for frame: int in FRAMES_TO_PAINT_BOTH_PLACES:
		await get_tree().process_frame


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and is_playing():
		get_viewport().set_input_as_handled()
		open_pause()


func _process(delta: float) -> void:
	if round_scene != null and _escape_hold.step(escape_held.call(), delta):
		open_pause()


func open_pause() -> void:
	if not is_playing() or pause_card != null:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_card = PAUSE_CARD.instantiate() as PauseCard
	pause_card.shows_the_keepsakes = round_scene != null
	pause_card.continue_requested.connect(close_pause)
	pause_card.title_requested.connect(back_to_title)
	pause_card.map_requested.connect(func() -> void: _look_at_the_keepsakes().open_map())
	pause_card.album_requested.connect(func() -> void: _look_at_the_keepsakes().open_album())
	pause_card.stamps_requested.connect(func() -> void: _look_at_the_keepsakes().open_stamp_album())
	add_child(pause_card)
	pause_card.open()


func close_pause() -> void:
	if pause_card == null:
		return
	pause_card.close()
	remove_child(pause_card)
	pause_card.queue_free()
	pause_card = null
	if mill_scene != null:
		mill_scene.capture_the_mouse()


func _look_at_the_keepsakes() -> Keepsakes:
	pause_card.visible = false
	keepsakes = Keepsakes.new(game_state if game_state != null else get_node(^"/root/GameState"))
	keepsakes.closed.connect(_put_the_keepsakes_back)
	add_child(keepsakes)
	return keepsakes


func _put_the_keepsakes_back() -> void:
	keepsakes.queue_free()
	keepsakes = null
	pause_card.open()


func back_to_title() -> void:
	close_pause()
	if mill_scene != null:
		mill_scene.keep()
		_leave(mill_scene)
		mill_scene = null
		_prepare_the_mill()
		_hang_both_places()
		_title.open(_title.mill_button())
	elif round_scene != null:
		round_scene.leave_for_later()
		_leave(round_scene)
		round_scene = null
		_prepare_the_village()
		_hang_both_places()
		_title.open(_title.village_button())


func _leave(place: Control) -> void:
	remove_child(place)
	place.queue_free()


func open_parent_space() -> void:
	if parent_space != null or is_playing():
		return
	parent_requested.emit()
	_title.visible = false
	parent_space = PARENT_SPACE_SCENE.instantiate() as ParentSpace
	parent_space.closed.connect(close_parent_space)
	parent_space.suivi_requested.connect(open_suivi)
	add_child(parent_space)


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
	_leave(parent_space)
	parent_space = null
	_leave(_village_ahead)
	_prepare_the_village()
	_hang_both_places()
	_title.open()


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


func _quit_game() -> void:
	get_tree().quit()
