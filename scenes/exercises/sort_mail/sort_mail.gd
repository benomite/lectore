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

var _parcels: Dictionary = {}  # id -> { "box": PanelContainer, "label": WordLabel, "hole": String, "placed": bool }
var _holes: Dictionary = {}  # étiquette -> { "slot": PanelContainer, "label": WordLabel, "stack": VBoxContainer }
var _busy: bool = false
var _confirming: bool = false
## La case du dernier dépôt (d'où le colis rebondit).
var _dropped_in: String = ""
var _line_index: int = 0
var _sound: AudioStreamPlayer

@onready var _instruction: WordLabel = %Instruction
@onready var _hole_row: HBoxContainer = %Holes
@onready var _parcel_row: HFlowContainer = %Parcels
@onready var _bubble: WordLabel = %Bubble


func _ready() -> void:
	_sound = AudioStreamPlayer.new()
	_sound.stream = make_boing()
	_sound.volume_db = -8.0
	add_child(_sound)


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
	return _bubble.text if _bubble.visible else ""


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
	_bubble.visible = false


func _build_holes() -> void:
	for hole: String in plan["holes"]:
		var slot := PanelContainer.new()
		slot.set_meta(&"hole", hole)
		slot.add_theme_stylebox_override(&"panel", _slot_style(false))
		slot.custom_minimum_size = Vector2(240, 160)
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 12)
		slot.add_child(column)
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		label.text = hole
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_hole_input.bind(hole, label))
		label.focus_entered.connect(_on_focus.bind(label, true))
		label.focus_exited.connect(_on_focus.bind(label, false))
		column.add_child(label)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override(&"separation", 8)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(stack)
		_hole_row.add_child(slot)
		_holes[hole] = {"slot": slot, "label": label, "stack": stack}


func _build_parcels() -> void:
	for entry: Dictionary in plan["parcels"]:
		var id: String = str(entry["id"])
		var box := PanelContainer.new()
		box.add_theme_stylebox_override(&"panel", _box_style(false))
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		label.text = str(entry["text"])
		label.syllables = entry["syllables"]
		label.colored_syllables = request.help_level >= COLORED_FROM_HELP
		label.focus_mode = Control.FOCUS_ALL
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_parcel_input.bind(id))
		label.focus_entered.connect(_on_focus.bind(label, true))
		label.focus_exited.connect(_on_focus.bind(label, false))
		box.add_child(label)
		_parcel_row.add_child(box)
		_parcels[id] = {"box": box, "label": label, "hole": str(entry["hole"]), "placed": false}


func _place(item_id: String) -> void:
	var parcel: Dictionary = _parcels[item_id]
	var hole: String = str(parcel["hole"])
	var box: Control = parcel["box"]
	box.get_parent().remove_child(box)
	(_holes[hole]["stack"] as Control).add_child(box)
	box.add_theme_stylebox_override(&"panel", _box_style(false))
	(parcel["label"] as WordLabel).colored_syllables = false
	parcel["placed"] = true
	held_id = ""
	_confirming = false
	_unlight()
	parcel_placed.emit(item_id, hole)


func _hold(item_id: String) -> void:
	if held_id != "" and _parcels.has(held_id):
		(_parcels[held_id]["box"] as Control).add_theme_stylebox_override(&"panel", _box_style(false))
	held_id = item_id
	if item_id != "":
		(_parcels[item_id]["box"] as Control).add_theme_stylebox_override(&"panel", _box_style(true))


func _light_hole(hole: String) -> void:
	_unlight()
	var slot: Control = _holes[hole]["slot"]
	slot.set_meta(&"lit", true)
	slot.add_theme_stylebox_override(&"panel", _slot_style(true))


func _unlight() -> void:
	for hole: String in _holes:
		var slot: Control = _holes[hole]["slot"]
		slot.remove_meta(&"lit")
		slot.modulate.a = 1.0
		slot.add_theme_stylebox_override(&"panel", _slot_style(false))


func _text_of(item_id: String) -> String:
	return str((_parcels[item_id]["label"] as WordLabel).text) if _parcels.has(item_id) else item_id


## Le colis rebondit hors de la case : une copie sans texte part de la case et retombe à sa place.
func _bounce_back(item_id: String, hole: String) -> void:
	if not is_inside_tree() or not _holes.has(hole) or not _parcels.has(item_id):
		return
	var box: Control = _parcels[item_id]["box"]
	var slot: Control = _holes[hole]["slot"]
	var ghost := Panel.new()
	ghost.add_theme_stylebox_override(&"panel", _box_style(false))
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


func _slot_style(lit: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.OCHRE, 0.55 if lit else 0.3)
	style.border_color = Palette.TERRACOTTA if lit else Palette.SEPIA
	style.set_border_width_all(8 if lit else 4)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	return style


func _box_style(held: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.OCHRE
	style.border_color = Palette.TERRACOTTA if held else Palette.SEPIA
	style.set_border_width_all(8 if held else 3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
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


func _on_hole_input(event: InputEvent, hole: String, _label: WordLabel) -> void:
	if _is_activation(event):
		get_viewport().set_input_as_handled()
		drop_in(hole)


static func _is_activation(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")


func _on_focus(label: WordLabel, focused: bool) -> void:
	# Étiquette visée : léger agrandissement (docs/03 « Les mots »).
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * (1.12 if focused else 1.0)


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
	_bubble.visible = true
	await _speak(text)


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
	var started: int = Time.get_ticks_msec()
	await get_tree().process_frame
	while speech.call(&"is_speaking") and Time.get_ticks_msec() - started < SPEECH_TIMEOUT_MS:
		await get_tree().process_frame


static func _load_lines(context: Variant) -> Dictionary:
	if context is Dictionary and (context as Dictionary).has("lines"):
		return context["lines"]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_CONTEXT))
	if data is Dictionary:
		return data.get("lines", {})
	push_error("SortMail: contexte par défaut illisible (%s)" % DEFAULT_CONTEXT)
	return {}
