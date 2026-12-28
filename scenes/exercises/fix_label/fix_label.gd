class_name FixLabel
extends Exercise
## Gabarit `fix_label` « Recoller l'étiquette » (docs/02) : l'étiquette du colis s'est
## déchirée ; l'enfant entend le mot et la recolle en choisissant les morceaux dans l'ordre.
## Tout se joue au stick (ou à la croix) et au bouton `interact` : aucune saisie au clavier.
## La logique du mot est dans FixLabelPuzzle ; ici, l'affichage, la voix et les commandes.

const TEMPLATE_ID: String = "fix_label"
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

## Répliques par défaut ; le contexte de mission (docs/05 `lines`) les remplace.
const INSTRUCTION: String = "Recolle l'étiquette du colis."
const ERROR_LINE: String = "Oh ! Mon colis a un drôle de nom !"
const SUCCESS_LINE: String = "Merci ! Mon étiquette est comme neuve."
const SHOW_ANSWER_LINE: String = "Regarde, voilà le bon mot :"
const CONFIRM_LINE: String = "Appuie pour recoller l'étiquette."
const HINT_LINES: Dictionary = {
	FixLabelPuzzle.HINT_FEWER_DECOYS: "Je retire un morceau en trop.",
	FixLabelPuzzle.HINT_FIRST_SYLLABLE: "Je te donne le début.",
}

## Rangées où se promène le curseur, de haut en bas.
enum Row { INSTRUCTION, BUBBLE, SLOTS, PIECES }

## Déplacements : le stick (move_*) et la croix (ui_*, qui a aussi les flèches).
const MOVES: Dictionary = {
	&"move_left": Vector2i.LEFT,
	&"move_right": Vector2i.RIGHT,
	&"move_forward": Vector2i.UP,
	&"move_back": Vector2i.DOWN,
	&"ui_left": Vector2i.LEFT,
	&"ui_right": Vector2i.RIGHT,
	&"ui_up": Vector2i.UP,
	&"ui_down": Vector2i.DOWN,
}
const INTERACT: StringName = &"interact"
## Chaque morceau et chaque case occupent la même place : un morceau posé ou retiré ne décale rien.
const PIECE_SIZE: Vector2 = Vector2(168, 88)

## Dit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Un puzzle par item de la demande, dans l'ordre.
var puzzles: Array[FixLabelPuzzle] = []
var current: int = 0
## Pour chaque puzzle, les morceaux à leur place d'origine : un morceau pris laisse un vide à sa place.
var trays: Array[PackedStringArray] = []

var _row: int = Row.PIECES
var _col: int = 0
var _confirming: bool = false
var _busy: bool = false
var _errors: int = 0  # pour varier les réactions de l'habitant
var _held: Dictionary = {}  # action -> bool : le stick ne bouge le curseur qu'une fois par poussée
var _speech: PackedStringArray = []

@onready var _instruction: WordLabel = %Instruction
@onready var _bubble: WordLabel = %Bubble
@onready var _parcel: Control = %Parcel
@onready var _slots: HBoxContainer = %Slots
@onready var _pieces: HBoxContainer = %Pieces


func _ready() -> void:
	_parcel.add_theme_stylebox_override(&"panel", PaperLabel.roomy_style(PaperLabel.Shape.TAG))
	StableSlot.wrap(_bubble)
	# Ouvert seul (sans tournée), l'écran montre une étiquette déchirée d'exemple.
	if SampleWeek.is_standalone(self):
		_start_sample.call_deferred()


func _start_sample() -> void:
	if request == null:
		start(SampleWeek.request_for(TEMPLATE_ID, 1))


func puzzle() -> FixLabelPuzzle:
	return puzzles[current] if current < puzzles.size() else null


## Le WordLabel sous le curseur (celui que lit le bouton de lecture).
func focused_label() -> WordLabel:
	var labels: Array[WordLabel] = _row_labels(_row)
	return labels[_col] if _col < labels.size() else null


## Les textes des cases de l'étiquette, des morceaux, de la bulle : ce que voit l'enfant.
func slot_texts() -> PackedStringArray:
	return _texts(_slots)


func piece_texts() -> PackedStringArray:
	return _texts(_pieces)


func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


# --- Commandes ---


func _input(event: InputEvent) -> void:
	if request == null or is_finished():
		return
	var direction := Vector2i.ZERO
	var matched: bool = false
	for action: StringName in MOVES:
		if not event.is_action(action):
			continue
		matched = true
		if event.is_action_pressed(action):
			if not _held.get(action, false):
				direction = MOVES[action]
			_held[action] = true
		elif event.is_action_released(action):
			_held[action] = false
	if matched:
		get_viewport().set_input_as_handled()
		if direction != Vector2i.ZERO:
			move_cursor(direction)
		return
	if event.is_action_pressed(INTERACT):
		get_viewport().set_input_as_handled()
		activate()


## Bouge le curseur d'une case (gauche/droite) ou d'une rangée (haut/bas).
func move_cursor(direction: Vector2i) -> void:
	if _busy:
		return
	if direction.y != 0:
		var row: int = _row + direction.y
		while row >= Row.INSTRUCTION and row <= Row.PIECES and _row_labels(row).is_empty():
			row += direction.y
		if row < Row.INSTRUCTION or row > Row.PIECES:
			return
		_row = row
	_col += direction.x
	_focus()


## Le bouton `interact` : poser le morceau visé, reprendre celui d'une case,
## ou valider la réponse montrée.
func activate() -> void:
	if _busy or puzzle() == null or is_finished():
		return
	_busy = true
	var item: String = puzzle().word_id
	if _confirming:
		_confirming = false
		await confirm_answer(item)
	else:
		match _row:
			Row.PIECES:
				if puzzle().place(puzzle().pool.find(focused_label().text)):
					_render()
					if puzzle().is_full():
						await answer(item, puzzle().is_correct(), "".join(puzzle().placed))
			Row.SLOTS:
				if puzzle().take_back(_col):
					_render()
			_:
				var label: WordLabel = focused_label()
				if label != null:
					_say(label.read_text())
	_busy = false
	_flush_speech()


## Les répliques d'une réponse partent à sa fin, d'où que vienne la réponse (le bouton ou la tournée).
func answer(item_id: String, correct: bool, chosen: String = "") -> void:
	await super(item_id, correct, chosen)
	_flush_speech()


func confirm_answer(item_id: String) -> void:
	await super(item_id)
	_flush_speech()


# --- Crochets d'Exercise ---


func _on_start() -> void:
	puzzles.clear()
	trays.clear()
	var items: Array = request.items
	for i: int in items.size():
		var word: Dictionary = _word_of(items[i])
		word["id"] = ExerciseRequest.item_id_of(items[i])
		puzzles.append(FixLabelPuzzle.create(word, request.help_level, request.seed + i))
		trays.append(puzzles[i].pool.duplicate())
	current = 0
	if not puzzles.is_empty():
		_present()
	_flush_speech()


func _react_to_error(_item_id: String) -> void:
	var lines: Array = _lines().get("error", [])
	var line: String = str(lines[_errors % lines.size()]) if not lines.is_empty() else ERROR_LINE
	_errors += 1
	_show_bubble(line)
	_say(line)
	_wobble()


func _reread(_item_id: String) -> void:
	var hint_line: String = str(_lines().get("hint", ""))
	_say(hint_line.replace("{word}", puzzle().spoken) if hint_line.contains("{word}") else puzzle().spoken)


func _give_hint(_item_id: String, attempt: int) -> String:
	var hint: String = ""
	if attempt <= 1 and puzzle().remove_decoy():
		hint = FixLabelPuzzle.HINT_FEWER_DECOYS
	elif puzzle().give_first():
		hint = FixLabelPuzzle.HINT_FIRST_SYLLABLE
	elif puzzle().remove_decoy():
		hint = FixLabelPuzzle.HINT_FEWER_DECOYS
	if hint != "":
		_say(HINT_LINES[hint])
	return hint


func _retry(_item_id: String) -> void:
	puzzle().reset()
	_row = Row.PIECES
	_col = 0
	_render()


func _show_answer(_item_id: String) -> void:
	puzzle().fill_answer()
	_say(SHOW_ANSWER_LINE)
	_say(puzzle().spoken)
	_render()


func _ask_confirmation(_item_id: String) -> void:
	_confirming = true
	_show_bubble(CONFIRM_LINE)
	_say(CONFIRM_LINE)
	_row = Row.SLOTS
	_col = 0
	_render()


func _on_item_done(_item_id: String) -> void:
	_confirming = false
	var lines: Array = _lines().get("success", [])
	var line: String = str(lines[current % lines.size()]) if not lines.is_empty() else SUCCESS_LINE
	_say(line)
	if current + 1 < puzzles.size():
		current += 1
		_present()
	else:
		_show_bubble(line)
		_render()


# --- Affichage ---


func _present() -> void:
	_confirming = false
	_bubble.visible = false
	var spoken: String = "%s : %s." % [INSTRUCTION.trim_suffix("."), puzzle().spoken]
	_instruction.text = INSTRUCTION
	_instruction.spoken_text = spoken
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", spoken)
	_say(spoken)
	_row = Row.PIECES
	_col = 0
	_render()


func _render() -> void:
	var p: FixLabelPuzzle = puzzle()
	_clear(_slots)
	_clear(_pieces)
	for slot: int in p.placed.size():
		var label: WordLabel = _new_label(p.placed[slot], Row.SLOTS, slot)
		if p.placed[slot] == "":
			label.add_theme_stylebox_override(&"panel", _empty_slot_style())
		_slots.add_child(label)
	var remaining: Dictionary = {}
	for piece: String in p.pool:
		remaining[piece] = int(remaining.get(piece, 0)) + 1
	var shown: int = 0
	for piece: String in trays[current]:
		if int(remaining.get(piece, 0)) > 0:
			remaining[piece] = int(remaining[piece]) - 1
			_pieces.add_child(_new_label(piece, Row.PIECES, shown))
			shown += 1
		else:
			_pieces.add_child(_gap())
	for label: WordLabel in [_instruction, _bubble]:
		_make_focusable(label, Row.INSTRUCTION if label == _instruction else Row.BUBBLE, 0)
	if _row_labels(_row).is_empty():
		_row = Row.PIECES if not _row_labels(Row.PIECES).is_empty() else Row.SLOTS
	_focus()


func _focus() -> void:
	var labels: Array[WordLabel] = _row_labels(_row)
	if labels.is_empty():
		return
	_col = clampi(_col, 0, labels.size() - 1)
	if labels[_col].is_inside_tree():
		labels[_col].grab_focus()


func _row_labels(row: int) -> Array[WordLabel]:
	var out: Array[WordLabel] = []
	match row:
		Row.INSTRUCTION:
			out.append(_instruction)
		Row.BUBBLE:
			if _bubble.visible:
				out.append(_bubble)
		Row.SLOTS:
			for child: Node in _slots.get_children():
				out.append(child as WordLabel)
		Row.PIECES:
			for child: Node in _pieces.get_children():
				if child is WordLabel:
					out.append(child as WordLabel)
	return out


func _new_label(text: String, row: int, col: int) -> WordLabel:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.text = text
	label.custom_minimum_size = PIECE_SIZE
	_make_focusable(label, row, col)
	return label


func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = PIECE_SIZE
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _make_focusable(label: WordLabel, row: int, col: int) -> void:
	label.focus_mode = Control.FOCUS_ALL
	if label.has_meta(&"fix_label_wired"):
		return
	label.set_meta(&"fix_label_wired", true)
	label.focus_entered.connect(func() -> void: _highlight(label, true))
	label.focus_exited.connect(func() -> void: _highlight(label, false))
	label.mouse_entered.connect(func() -> void: _highlight(label, true))
	label.mouse_exited.connect(func() -> void: _highlight(label, label.has_focus()))
	# Souris en secours (docs/01 « Contrôles ») : un clic vise et active.
	label.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_row = row
			_col = col
			_focus()
			activate())


func _highlight(label: WordLabel, on: bool) -> void:
	PointerFrame.apply(label, on)


## Case vide de l'étiquette : papier, bord sépia, sans texte.
func _empty_slot_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PAPER
	style.border_color = Palette.SEPIA
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	return style


func _show_bubble(line: String) -> void:
	_bubble.text = line
	_bubble.visible = true


## L'habitant s'étonne : le colis tangue un peu, sans bruit d'échec.
func _wobble() -> void:
	if not is_inside_tree():
		return
	_parcel.pivot_offset = _parcel.size / 2.0
	var tween: Tween = create_tween()
	for angle: float in [-0.05, 0.05, -0.03, 0.0]:
		tween.tween_property(_parcel, "rotation", angle, 0.08)


func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _texts(container: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in container.get_children():
		if child is WordLabel:
			out.append((child as WordLabel).text)
	return out


# --- Données et voix ---


func _lines() -> Dictionary:
	if request != null and request.context is Dictionary:
		var lines: Variant = (request.context as Dictionary).get("lines", {})
		if lines is Dictionary:
			return lines
	return {}


## Un item de la demande en fiche de mot (docs/05) : tel quel, ou cherché dans WordBank.
func _word_of(item: Variant) -> Dictionary:
	if item is Dictionary:
		return (item as Dictionary).duplicate()
	var id: String = ExerciseRequest.item_id_of(item)
	var bank: Node = get_node_or_null(^"/root/WordBank")
	if bank != null:
		var word: Dictionary = bank.call(&"get_word", id)
		if not word.is_empty():
			return word.duplicate()
	return {"id": id, "text": id}


## Les répliques d'une même étape partent ensemble : une voix ne coupe pas la précédente.
func _say(text: String) -> void:
	if not text.strip_edges().is_empty():
		_speech.append(text)


func _flush_speech() -> void:
	if _speech.is_empty():
		return
	var text: String = " ".join(_speech)
	_speech.clear()
	speaker.call(text)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
