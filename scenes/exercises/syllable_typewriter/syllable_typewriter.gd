class_name SyllableTypewriter
extends Exercise
## Gabarit `syllable_typewriter` « La machine à écrire à syllabes » (docs/02) : une lettre d'habitant
## a un blanc à la place d'un mot de la semaine. L'enfant l'écrit syllabe par syllabe, en choisissant
## chaque syllabe parmi la bonne et ses sosies, puis il finit le mot avec quelques lettres seules
## quand il en faut. « Réécouter » lit le mot à tout moment.
## Tout se joue au stick (ou à la croix) et au bouton `interact` : aucune saisie au clavier.
## La logique du mot est dans SyllableTypewriterPuzzle ; ici, l'affichage, la voix et les commandes.
##
## Une mauvaise puce ne coûte rien : réaction drôle, mot relu, indice (un sosie de moins), et on
## réessaie. Au dernier essai, le mot s'écrit tout seul, il est lu, et l'enfant le valide lui-même.

const TEMPLATE_ID: String = "syllable_typewriter"
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

## Répliques par défaut ; le contexte de mission (docs/05 `lines`) les remplace.
const INSTRUCTION: String = "Complète la lettre."
const LETTER_LEAD: String = "Cher facteur, apporte-moi"
const LISTEN_LABEL: String = "Réécouter"
const ERROR_LINE: String = "Oh ! Ma machine a éternué !"
const SUCCESS_LINE: String = "Merci ! Ma lettre est parfaite."
const SHOW_ANSWER_LINE: String = "Regarde, voilà le bon mot :"
const CONFIRM_LINE: String = "Appuie pour finir la lettre."
const HINT_LINES: Dictionary = {
	SyllableTypewriterPuzzle.HINT_FEWER_DECOYS: "Je retire une touche en trop.",
}

## Rangées où se promène le curseur, de haut en bas.
enum Row { INSTRUCTION, BUBBLE, LISTEN, CHIPS }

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
## Chaque puce occupe la même place, qu'elle soit encore proposée ou retirée par un indice.
const CHIP_SIZE: Vector2 = Vector2(168, 88)

## Dit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Un puzzle par item de la demande, dans l'ordre.
var puzzles: Array[SyllableTypewriterPuzzle] = []
var current: int = 0

var _tray: PackedStringArray = []  # les puces de l'étape, à leur place d'origine
var _tray_step: int = -1
var _cells: int = 0
var _row: int = Row.CHIPS
var _col: int = 0
var _confirming: bool = false
var _busy: bool = false
var _errors: int = 0  # pour varier les réactions de l'habitant
var _held: Dictionary = {}  # action -> bool : le stick ne bouge le curseur qu'une fois par poussée
var _speech: PackedStringArray = []

@onready var _instruction: WordLabel = %Instruction
@onready var _bubble: WordLabel = %Bubble
@onready var _letter: Control = %Letter
@onready var _lead: WordLabel = %Lead
@onready var _blank: WordLabel = %Blank
@onready var _listen: WordLabel = %Listen
@onready var _chips: HBoxContainer = %Chips


func _ready() -> void:
	_letter.add_theme_stylebox_override(&"panel", PaperLabel.roomy_style(PaperLabel.Shape.LETTER))
	StableSlot.wrap(_bubble)


func puzzle() -> SyllableTypewriterPuzzle:
	return puzzles[current] if current < puzzles.size() else null


## Le WordLabel sous le curseur (celui que lit le bouton de lecture).
func focused_label() -> WordLabel:
	var labels: Array[WordLabel] = _row_labels(_row)
	return labels[_col] if _col < labels.size() else null


## Ce que voit l'enfant : le blanc de la lettre, les puces, la bulle.
func blank_text() -> String:
	return _blank.text


func chip_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _chips.get_children():
		if child is WordLabel:
			out.append((child as WordLabel).text)
	return out


func bubble_text() -> String:
	return _bubble.text if _bubble.visible else ""


## La phrase de la lettre, mot compris : ce que lit « Réécouter » en plus du mot.
func sentence() -> String:
	return "%s %s." % [LETTER_LEAD, puzzle().spoken]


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


## Bouge le curseur d'une puce (gauche/droite) ou d'une rangée (haut/bas).
func move_cursor(direction: Vector2i) -> void:
	if _busy:
		return
	if direction.y != 0:
		var row: int = _row + direction.y
		while row >= Row.INSTRUCTION and row <= Row.CHIPS and _row_labels(row).is_empty():
			row += direction.y
		if row < Row.INSTRUCTION or row > Row.CHIPS:
			return
		_row = row
	_col += direction.x
	_focus()


## Le bouton `interact` : taper la puce visée, réécouter le mot, ou valider la réponse montrée.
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
			Row.CHIPS:
				if puzzle().pick(_col):
					_col = 0
					_render()
					if puzzle().is_complete():
						await answer(item, true)
				else:
					await answer(item, false)
			Row.LISTEN:
				_say(puzzle().spoken)
			_:
				var label: WordLabel = focused_label()
				if label != null:
					_say(label.read_text())
	_busy = false
	_flush_speech()


# --- Crochets d'Exercise ---


func _on_start() -> void:
	puzzles.clear()
	var items: Array = request.items
	for i: int in items.size():
		var word: Dictionary = _word_of(items[i])
		word["id"] = ExerciseRequest.item_id_of(items[i])
		puzzles.append(SyllableTypewriterPuzzle.create(word, request.help_level, request.seed + i))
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


func _give_hint(_item_id: String, _attempt: int) -> String:
	if not puzzle().remove_decoy():
		return ""
	_say(HINT_LINES[SyllableTypewriterPuzzle.HINT_FEWER_DECOYS])
	return SyllableTypewriterPuzzle.HINT_FEWER_DECOYS


func _retry(_item_id: String) -> void:
	_row = Row.CHIPS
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
	_row = Row.LISTEN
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
	var spoken: String = "%s %s" % [INSTRUCTION, sentence()]
	_instruction.text = INSTRUCTION
	_instruction.spoken_text = spoken
	_lead.text = ("%s %s" % [LETTER_LEAD, puzzle().article]).strip_edges()
	_lead.spoken_text = sentence()
	_blank.spoken_text = sentence()
	_blank.custom_minimum_size.x = maxf(_blank.width_for(puzzle().text), _blank.width_for("____"))
	_tray_step = -1
	_cells = 0
	for choice: PackedStringArray in puzzle().choices:
		_cells = maxi(_cells, choice.size())
	_listen.text = LISTEN_LABEL
	_listen.spoken_text = puzzle().spoken
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", spoken)
	_say(spoken)
	_row = Row.CHIPS
	_col = 0
	_render()


func _render() -> void:
	var p: SyllableTypewriterPuzzle = puzzle()
	_render_blank(p)
	_clear(_chips)
	var shown: PackedStringArray = p.chips()
	if p.typed.size() != _tray_step:
		_tray = shown.duplicate()
		_tray_step = p.typed.size()
	var remaining: PackedStringArray = shown.duplicate()
	var visible_count: int = 0
	for chip: String in _tray:
		var at: int = remaining.find(chip)
		if at >= 0:
			remaining.remove_at(at)
			_chips.add_child(_new_label(chip, Row.CHIPS, visible_count))
			visible_count += 1
		else:
			_chips.add_child(_gap())
	for _spare: int in range(_tray.size(), _cells):
		_chips.add_child(_gap())
	for label: WordLabel in [_instruction, _bubble, _listen]:
		_make_focusable(label, _row_of(label), 0)
	if _row_labels(_row).is_empty():
		_row = Row.CHIPS if not _row_labels(Row.CHIPS).is_empty() else Row.LISTEN
	_focus()


## Le blanc de la lettre : des tirets tant qu'il est vide, puis le mot en syllabes colorées.
func _render_blank(p: SyllableTypewriterPuzzle) -> void:
	_blank.colored_syllables = false
	var pieces: PackedStringArray = p.display_pieces()
	if pieces.is_empty():
		_blank.text = "____"
		return
	if p.text.contains(" ") and p.is_complete():
		_blank.text = p.text
		return
	_blank.syllables = pieces
	_blank.text = p.written()
	_blank.colored_syllables = true


func _row_of(label: WordLabel) -> int:
	if label == _instruction:
		return Row.INSTRUCTION
	return Row.BUBBLE if label == _bubble else Row.LISTEN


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
		Row.LISTEN:
			out.append(_listen)
		Row.CHIPS:
			for child: Node in _chips.get_children():
				if child is WordLabel:
					out.append(child as WordLabel)
	return out


func _new_label(text: String, row: int, col: int) -> WordLabel:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.text = text
	label.custom_minimum_size = CHIP_SIZE
	_make_focusable(label, row, col)
	return label


func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = CHIP_SIZE
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _make_focusable(label: WordLabel, row: int, col: int) -> void:
	label.focus_mode = Control.FOCUS_ALL
	if label.has_meta(&"typewriter_wired"):
		return
	label.set_meta(&"typewriter_wired", true)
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


func _show_bubble(line: String) -> void:
	_bubble.text = line
	_bubble.visible = true


## L'habitant s'étonne : la lettre tangue un peu, sans bruit d'échec.
func _wobble() -> void:
	if not is_inside_tree():
		return
	_letter.pivot_offset = _letter.size / 2.0
	var tween: Tween = create_tween()
	for angle: float in [-0.05, 0.05, -0.03, 0.0]:
		tween.tween_property(_letter, "rotation", angle, 0.08)


func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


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
