class_name SortMail
extends Exercise
## Gabarit `sort_mail` (docs/02) : le tri du matin au bureau de poste. Des colis portent chacun un
## mot ; 2 ou 3 cases portent une syllabe ou un son (« on », « an »…). L'enfant prend un colis,
## puis le dépose dans la bonne case, à la manette : `interact` sur un colis le saisit, `interact`
## sur une case l'y dépose, `ui_cancel` le repose. Les étiquettes se lisent à voix haute
## (bouton de lecture sur l'étiquette visée) ; saisir un colis lit son mot, viser une case la lit.
##
## Un colis = un item de la demande (SortMailPlan.build choisit les cases). Mauvaise case : le colis
## rebondit avec un « boing » rigolo (jamais un son d'échec), son mot est relu, un indice apparaît
## (syllabes colorées, puis la bonne case s'éclaire). Au dernier essai, la bonne case est montrée
## et lue, et l'enfant y dépose lui-même le colis. Quand tout est rangé, la tournée peut partir.

signal parcel_bounced(item_id: String, hole: String)
signal parcel_placed(item_id: String, hole: String)

const DEFAULT_CONTEXT: String = "res://data/contexts/poste_tri.json"
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
## Niveau d'aide à partir duquel les syllabes sont colorées d'emblée.
const COLORED_FROM_HELP: int = 2
const HINT_COLORED: String = "colored_syllables"
const HINT_HOLE: String = "hole_highlight"
## Chaque colis, posé comme rangé, occupe la même place : rien ne bouge quand un colis part.
const PARCEL_SIZE: Vector2 = Vector2(260, 90)
const PARCEL_MARGIN: float = 20.0
const HOLE_HEADER_HEIGHT: float = 90.0
const HOLE_PADDING: float = 28.0
const HOLE_SEPARATION: float = 8.0
const BUBBLE_HEIGHT: float = 140.0
const LIFT_SCALE: float = 1.18
const POINTED_SCALE: float = 1.05
const BOUNCE_S: float = 0.45
const BOING_S: float = 0.35
const BOING_RATE: int = 22050
## Durée maximale d'attente d'une lecture : un pilote de voix muet ne bloque jamais l'exercice.
const SPEECH_TIMEOUT_MS: int = 15000

## Lit un texte à voix haute. Par défaut l'autoload Speech ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Les répliques du contexte.
var lines: Dictionary = {}
## Le tri en cours (SortMailPlan.build) : `mode`, `holes`, `parcels`, `unplaced`.
var plan: Dictionary = {}
## Le colis dans la main de l'enfant, "" s'il n'en tient aucun.
var held_id: String = ""
## Combien de « boing » ont été joués.
var boings: int = 0
## Combien de fois un colis a été saisi avec son petit son.
var pickups: int = 0

var _parcels: Dictionary = {}  # id -> { "box": PanelContainer, "label": WordLabel, "hole": String, "placed": bool, "place": Control }
var _holes: Dictionary = {}  # étiquette -> { "slot": PanelContainer, "label": WordLabel, "stack": VBoxContainer }
var _busy: bool = false
var _confirming: bool = false
## La case du dernier dépôt (d'où le colis rebondit).
var _dropped_in: String = ""
var _line_index: int = 0
var _pointed: Control = null
var _sound: AudioStreamPlayer
var _grab_sound: AudioStreamPlayer

@onready var _instruction: WordLabel = %Instruction
@onready var _hole_row: HBoxContainer = %Holes
@onready var _parcel_row: HFlowContainer = %Parcels
@onready var _bubble: WordLabel = %Bubble


func _ready() -> void:
	_sound = _make_player(make_boing(), -8.0)
	_grab_sound = _make_player(SoundSynth.sfx(&"pickup"), -6.0)
	_bubble.custom_minimum_size.y = BUBBLE_HEIGHT
	_show_bubble(false)


# --- Les gestes de l'enfant ---


## Saisit le colis `item_id` (ou le repose s'il est déjà en main). Un colis rangé se relit seulement.
func take(item_id: String) -> void:
	if _busy or not _parcels.has(item_id):
		return
	var parcel: Dictionary = _parcels[item_id]
	if parcel["placed"]:
		_read(_text_of(item_id))
		return
	if _confirming and held_id != item_id:
		return
	if held_id == item_id and not _confirming:
		release()
		return
	_hold(item_id)
	_read(_text_of(item_id))
	_focus_first_hole()


## Repose le colis en main. Sans effet pendant la validation de la réponse montrée.
func release() -> void:
	if held_id == "" or _confirming:
		return
	var id: String = held_id
	_hold("")
	_focus_parcel(id)


## Dépose le colis en main dans la case `hole`. Sans colis en main, lit seulement la case.
func drop_in(hole: String) -> void:
	if _busy or not _holes.has(hole):
		return
	if held_id == "":
		_read(hole)
		return
	var id: String = held_id
	if _confirming and hole != str(_parcels[id]["hole"]):
		return
	_busy = true
	_dropped_in = hole
	if _confirming:
		_confirming = false
		await confirm_answer(id)
	else:
		await answer(id, hole == str(_parcels[id]["hole"]))
	_busy = false


## Les étiquettes des cases, dans l'ordre affiché.
func hole_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in _hole_row.get_children():
		var label: Variant = node.get_meta(&"hole", "")
		out.append(str(label))
	return out


## Les colis qui attendent encore dans la rangée, dans l'ordre affiché.
func waiting_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _parcels:
		if not _parcels[id]["placed"] and not (_parcels[id]["box"] as Node).is_queued_for_deletion():
			out.append(id)
	return out


## La case où est rangé un colis, "" s'il attend encore.
func hole_of(item_id: String) -> String:
	var parcel: Dictionary = _parcels.get(item_id, {})
	return str(parcel.get("hole", "")) if parcel.get("placed", false) else ""


## La bonne case d'un colis.
func right_hole_of(item_id: String) -> String:
	return str((_parcels.get(item_id, {}) as Dictionary).get("hole", ""))


## Le cadre d'un colis (sa boîte), à l'écran.
func box_of(item_id: String) -> Control:
	return _parcels[item_id]["box"]


## Le cadre d'une case, à l'écran.
func slot_of(hole: String) -> Control:
	return _holes[hole]["slot"]


## Ce que l'enfant vise (souris, clavier ou manette) : un colis ou une case, null sinon.
func pointed() -> Control:
	return _pointed


## Les colis rangés dans une case.
func parcels_in(hole: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _parcels:
		if _parcels[id]["placed"] and _parcels[id]["hole"] == hole:
			out.append(id)
	return out


func instruction_text() -> String:
	return _instruction.text


func bubble_text() -> String:
	return _bubble.text if _bubble.modulate.a > 0.0 else ""


## La case éclairée pour aider, "" s'il n'y en a pas.
func highlighted_hole() -> String:
	for hole: String in _holes:
		if (_holes[hole]["slot"] as Control).has_meta(&"lit"):
			return hole
	return ""


## Le colis `item_id` montre-t-il ses syllabes colorées ?
func syllables_colored(item_id: String) -> bool:
	return _parcels.has(item_id) and (_parcels[item_id]["label"] as WordLabel).colored_syllables


## Le « boing » du rebond : un glissando court qui monte puis descend, doux et rigolo.
static func make_boing() -> AudioStreamWAV:
	var count: int = int(BOING_RATE * BOING_S)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / count
		var frequency: float = (260.0 + 520.0 * sin(t * PI)) * (1.0 + 0.06 * sin(t * 70.0))
		phase += TAU * frequency / BOING_RATE
		var envelope: float = (1.0 - t) * minf(1.0, t * 40.0)
		data.encode_s16(i * 2, int(sin(phase) * envelope * 0.5 * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = BOING_RATE
	stream.stereo = false
	stream.data = data
	return stream


# --- Crochets d'Exercise ---


func _on_start() -> void:
	lines = _load_lines(request.context)
	plan = SortMailPlan.build(request.items, request.seed)
	held_id = ""
	_busy = false
	_confirming = false
	_clear()
	_build_holes()
	_build_parcels()
	var instruction: String = str(lines.get("intro_sound" if plan["mode"] == SortMailPlan.MODE_SOUND else "intro", ""))
	_instruction.text = instruction
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", instruction)
	_focus_first_parcel()
	# Des mots qui n'entrent dans aucune case (une semaine sans syllabe ni son commun) ne bloquent pas la tournée.
	for id: String in plan["unplaced"]:
		answer.call_deferred(id, true)
	await _speak(instruction)


func _react_to_error(item_id: String) -> void:
	var hole: String = _dropped_in
	_play_boing()
	_bounce_back(item_id, hole)
	parcel_bounced.emit(item_id, hole)
	_hold("")
	var reactions: Array = lines.get("error", [])
	if not reactions.is_empty():
		_line_index += 1
		await _say(str(reactions[(_line_index - 1) % reactions.size()]))


func _reread(item_id: String) -> void:
	await _speak(_text_of(item_id))


func _give_hint(item_id: String, attempt: int) -> String:
	var key: String = "hint_sound" if plan["mode"] == SortMailPlan.MODE_SOUND else "hint"
	await _say(str(lines.get(key, "{word}")).replace("{word}", _text_of(item_id)))
	if attempt <= 1 and not syllables_colored(item_id):
		(_parcels[item_id]["label"] as WordLabel).colored_syllables = true
		return HINT_COLORED
	_light_hole(str(_parcels[item_id]["hole"]))
	return HINT_HOLE


func _retry(item_id: String) -> void:
	_focus_parcel(item_id)


func _show_answer(item_id: String) -> void:
	var right: String = str(_parcels[item_id]["hole"])
	_light_hole(right)
	for hole: String in _holes:
		(_holes[hole]["slot"] as Control).modulate.a = 1.0 if hole == right else 0.4
	(_parcels[item_id]["label"] as WordLabel).colored_syllables = true
	await _say(str(lines.get("show", "{word}")).replace("{word}", _text_of(item_id)))


func _ask_confirmation(item_id: String) -> void:
	_confirming = true
	_hold(item_id)
	_focus_hole(str(_parcels[item_id]["hole"]))


func _on_item_done(item_id: String) -> void:
	if not _parcels.has(item_id):
		return  # un mot sans case : rien à ranger
	_place(item_id)
	var line: String = ""
	if waiting_ids().is_empty():
		line = str(lines.get("done", ""))
	else:
		var cheers: Array = lines.get("success", [])
		if not cheers.is_empty():
			_line_index += 1
			line = str(cheers[(_line_index - 1) % cheers.size()])
	_focus_first_parcel()
	await _say(line)


# --- Interne ---


func _clear() -> void:
	for child: Node in _hole_row.get_children():
		_hole_row.remove_child(child)
		child.queue_free()
	for child: Node in _parcel_row.get_children():
		_parcel_row.remove_child(child)
		child.queue_free()
	_holes.clear()
	_parcels.clear()
	_pointed = null
	_show_bubble(false)


func _build_holes() -> void:
	var counts: Dictionary = {}
	for entry: Dictionary in plan["parcels"]:
		counts[str(entry["hole"])] = int(counts.get(str(entry["hole"]), 0)) + 1
	var most: int = 1
	for hole: String in plan["holes"]:
		most = maxi(most, int(counts.get(hole, 0)))
	var stack_height: float = most * PARCEL_SIZE.y + (most - 1) * HOLE_SEPARATION
	for hole: String in plan["holes"]:
		var slot := PanelContainer.new()
		slot.set_meta(&"hole", hole)
		slot.custom_minimum_size = Vector2(PARCEL_SIZE.x + 2.0 * HOLE_PADDING, HOLE_HEADER_HEIGHT + stack_height + 2.0 * HOLE_PADDING)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_hole_input.bind(hole))
		slot.mouse_entered.connect(_point_at.bind(slot))
		slot.mouse_exited.connect(_unpoint.bind(slot))
		slot.resized.connect(_center_pivot.bind(slot))
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 12)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(column)
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		label.text = hole
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.gui_input.connect(_on_hole_input.bind(hole))
		label.focus_entered.connect(_point_at.bind(slot))
		label.focus_exited.connect(_unpoint.bind(slot))
		column.add_child(label)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override(&"separation", int(HOLE_SEPARATION))
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(stack)
		_hole_row.add_child(slot)
		_holes[hole] = {"slot": slot, "label": label, "stack": stack}
	_refresh_frames()


func _build_parcels() -> void:
	for entry: Dictionary in plan["parcels"]:
		var id: String = str(entry["id"])
		var box := PanelContainer.new()
		box.custom_minimum_size = PARCEL_SIZE
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.gui_input.connect(_on_parcel_input.bind(id))
		box.mouse_entered.connect(_point_at.bind(box))
		box.mouse_exited.connect(_unpoint.bind(box))
		box.resized.connect(_center_pivot.bind(box))
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		label.max_width = PARCEL_SIZE.x - 2.0 * PARCEL_MARGIN
		label.text = str(entry["text"])
		label.syllables = entry["syllables"]
		label.colored_syllables = request.help_level >= COLORED_FROM_HELP
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.gui_input.connect(_on_parcel_input.bind(id))
		label.focus_entered.connect(_point_at.bind(box))
		label.focus_exited.connect(_unpoint.bind(box))
		box.add_child(label)
		_parcel_row.add_child(box)
		_parcels[id] = {"box": box, "label": label, "hole": str(entry["hole"]), "placed": false, "place": null}
	_refresh_frames()
	_link_focus()


func _place(item_id: String) -> void:
	var parcel: Dictionary = _parcels[item_id]
	var hole: String = str(parcel["hole"])
	var box: Control = parcel["box"]
	var place := Control.new()
	place.custom_minimum_size = PARCEL_SIZE
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: Node = box.get_parent()
	row.add_child(place)
	row.move_child(place, box.get_index())
	row.remove_child(box)
	(_holes[hole]["stack"] as Control).add_child(box)
	(parcel["label"] as Control).focus_mode = Control.FOCUS_NONE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parcel["label"] as WordLabel).colored_syllables = false
	parcel["place"] = place
	parcel["placed"] = true
	held_id = ""
	_confirming = false
	_unlight()
	_refresh_frames()
	_link_focus()
	parcel_placed.emit(item_id, hole)


func _hold(item_id: String) -> void:
	held_id = item_id
	if item_id != "":
		_play_pickup()
	_refresh_frames()


func _light_hole(hole: String) -> void:
	_unlight()
	(_holes[hole]["slot"] as Control).set_meta(&"lit", true)
	_refresh_frames()


func _unlight() -> void:
	for hole: String in _holes:
		var slot: Control = _holes[hole]["slot"]
		slot.remove_meta(&"lit")
		slot.modulate.a = 1.0
	_refresh_frames()


func _text_of(item_id: String) -> String:
	return str((_parcels[item_id]["label"] as WordLabel).text) if _parcels.has(item_id) else item_id


## Le colis rebondit hors de la case : une copie sans texte part de la case et retombe à sa place.
func _bounce_back(item_id: String, hole: String) -> void:
	if not is_inside_tree() or not _holes.has(hole) or not _parcels.has(item_id):
		return
	var box: Control = _parcels[item_id]["box"]
	var slot: Control = _holes[hole]["slot"]
	var ghost := Panel.new()
	ghost.add_theme_stylebox_override(&"panel", _box_style(false, false))
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.top_level = true
	ghost.size = Vector2(120, 80)
	add_child(ghost)
	ghost.position = slot.get_global_rect().get_center() - ghost.size / 2.0
	var target: Vector2 = box.get_global_rect().get_center() - ghost.size / 2.0
	var tween: Tween = create_tween()
	tween.tween_property(ghost, "position", target, BOUNCE_S).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ghost.queue_free)
	box.pivot_offset = box.size / 2.0
	var wobble: Tween = create_tween()
	wobble.tween_interval(BOUNCE_S * 0.7)
	wobble.tween_property(box, "rotation", 0.07, 0.07)
	wobble.tween_property(box, "rotation", -0.07, 0.1)
	wobble.tween_property(box, "rotation", 0.0, 0.07)


func _play_boing() -> void:
	boings += 1
	if _sound != null and is_inside_tree():
		_sound.play()


func _make_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player


func _play_pickup() -> void:
	pickups += 1
	if _grab_sound != null and is_inside_tree():
		_grab_sound.play()


func _point_at(target: Control) -> void:
	_pointed = target
	_refresh_frames()


func _unpoint(target: Control) -> void:
	if _pointed == target:
		_pointed = null
		_refresh_frames()


func _center_pivot(control: Control) -> void:
	control.pivot_offset = control.size / 2.0


## Les cadres : le colis en main est soulevé dans un gros cadre terracotta avec une ombre ; la case
## ou le colis visé (souris, clavier ou manette) a un cadre sépia épais ; la case éclairée garde le sien.
## Tout se joue en cadre, échelle et ombre : jamais la place d'un élément.
func _refresh_frames() -> void:
	for hole: String in _holes:
		var slot: Control = _holes[hole]["slot"]
		var lit: bool = slot.has_meta(&"lit")
		slot.add_theme_stylebox_override(&"panel", _slot_style(lit, slot == _pointed))
		slot.scale = Vector2.ONE * (POINTED_SCALE if slot == _pointed and not lit else 1.0)
	for id: String in _parcels:
		var box: Control = _parcels[id]["box"]
		var held: bool = id == held_id
		box.add_theme_stylebox_override(&"panel", _box_style(held, box == _pointed))
		box.scale = Vector2.ONE * (LIFT_SCALE if held else POINTED_SCALE if box == _pointed else 1.0)
		box.z_index = 1 if held or box == _pointed else 0


func _slot_style(lit: bool, pointed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.OCHRE, 0.55 if lit else 0.3)
	style.border_color = Palette.TERRACOTTA if lit else Palette.SEPIA
	style.set_border_width_all(10 if lit else 8 if pointed else 4)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(HOLE_PADDING / 2.0)
	return style


func _box_style(held: bool, pointed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.OCHRE
	style.border_color = Palette.TERRACOTTA if held else Palette.SEPIA
	style.set_border_width_all(10 if held else 7 if pointed else 3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(PARCEL_MARGIN / 2.0)
	if held:
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
		style.shadow_size = 18
		style.shadow_offset = Vector2(0, 14)
	return style


# --- Saisie ---


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and held_id != "" and not _confirming and not _busy:
		get_viewport().set_input_as_handled()
		release()


func _on_parcel_input(event: InputEvent, item_id: String) -> void:
	if _is_activation(event):
		get_viewport().set_input_as_handled()
		take(item_id)


func _on_hole_input(event: InputEvent, hole: String) -> void:
	if _is_activation(event):
		get_viewport().set_input_as_handled()
		drop_in(hole)


static func _is_activation(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")


## Le stick et les flèches vont de case en case et de colis en colis, dans l'ordre affiché : jamais ailleurs.
func _link_focus() -> void:
	if not is_inside_tree():
		return
	var holes: Array[Control] = []
	for node: Node in _hole_row.get_children():
		holes.append(_holes[str(node.get_meta(&"hole", ""))]["label"])
	var parcels: Array[Control] = []
	for id: String in waiting_ids():
		parcels.append(_parcels[id]["label"])
	_chain_horizontally(holes)
	_chain_horizontally(parcels)


static func _chain_horizontally(controls: Array[Control]) -> void:
	for index: int in controls.size():
		var control: Control = controls[index]
		control.focus_neighbor_left = control.get_path_to(controls[maxi(index - 1, 0)])
		control.focus_neighbor_right = control.get_path_to(controls[mini(index + 1, controls.size() - 1)])


func _focus_first_parcel() -> void:
	for id: String in waiting_ids():
		_focus_parcel(id)
		return


func _focus_parcel(item_id: String) -> void:
	if is_inside_tree() and _parcels.has(item_id):
		(_parcels[item_id]["label"] as Control).grab_focus()


func _focus_first_hole() -> void:
	for node: Node in _hole_row.get_children():
		_focus_hole(str(node.get_meta(&"hole", "")))
		return


func _focus_hole(hole: String) -> void:
	if is_inside_tree() and _holes.has(hole):
		(_holes[hole]["label"] as Control).grab_focus()


# --- Voix ---


func _say(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_bubble.text = text
	_show_bubble(true)
	await _speak(text)


## La bulle garde sa place : elle s'efface au lieu de disparaître, la page ne bouge pas.
func _show_bubble(shown: bool) -> void:
	_bubble.modulate.a = 1.0 if shown else 0.0


## Lit `text` et attend la fin de la lecture : les répliques ne se coupent pas.
func _speak(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	await speaker.call(text)


## Lit `text` sans attendre (saisir un colis, viser une case).
func _read(text: String) -> void:
	if not text.strip_edges().is_empty():
		speaker.call(text)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech == null or not is_inside_tree():
		return
	speech.call(&"speak", text)
	await SpeechWait.until_done(self, speech, SPEECH_TIMEOUT_MS)


static func _load_lines(context: Variant) -> Dictionary:
	if context is Dictionary and (context as Dictionary).has("lines"):
		return context["lines"]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_CONTEXT))
	if data is Dictionary:
		return PostmanName.fill_data(data.get("lines", {}))
	push_error("SortMail: contexte par défaut illisible (%s)" % DEFAULT_CONTEXT)
	return {}
