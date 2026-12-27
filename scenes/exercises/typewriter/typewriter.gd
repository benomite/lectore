class_name Typewriter
extends Exercise
## Gabarit `typewriter` (docs/02) : écrire seul. Le mot est dicté (lu à voix haute, à volonté) ;
## l'enfant l'écrit lettre à lettre sur la machine à écrire de la poste, à cadran (direction B de
## docs/captures/55/direction.md) : on pousse le stick vers la lettre, l'aiguille la montre, elle
## s'affiche en grand au centre, `interact` la tape, `cancel` efface. Clavier : les flèches (ou
## WASD) tournent l'aiguille d'un cran, Espace tape, Échap efface. Les accents sont à part, sur un
## deuxième cadran derrière un bouton.
##
## Le mot est validé tout seul quand tous les blancs sont remplis. Aucune pression de temps.
## Erreur : réplique drôle, mot relu, indice (première lettre, puis plus de lettres), nouvel essai.
## Au dernier essai, le mot est montré et lu, et l'enfant le recopie lui-même pour valider.
## Textes : les répliques du contexte de mission (`request.context`, format docs/05), le contexte
## par défaut sinon. Tout texte lu est confié à ReadAloud ; le mot dicté se rejoue à volonté.

## Le contexte de mission utilisé si la demande n'en porte pas.
const DEFAULT_CONTEXT: String = "res://data/contexts/poste_machine.json"
## Niveau d'aide à partir duquel la première lettre est donnée d'emblée.
const FIRST_LETTER_FROM_HELP: int = 2
const REPLAY_LABEL: String = "Réécouter"
const ACCENTS_LABEL: String = "Accents"
const LETTERS_LABEL: String = "Lettres"
const ERASE_LABEL: String = "Effacer"
const DIAL_RADIUS: float = 220.0
## Tailles de la lettre dictée, de la plus grande à la plus petite (voir `_fit_letter_height`).
const LETTER_FONT_SIZES: Array[int] = [48, 40, 34, 30, 26, 24]
## Le mot de la démo (scène lancée seule, par exemple pour une capture).
const DEMO_WORD: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]}
## Durée maximale d'attente d'une lecture : un pilote de voix muet ne bloque jamais l'exercice.
const SPEECH_TIMEOUT_MS: int = 15000
const LETTER_SCENE: PackedScene = preload("res://scenes/ui/word_label.tscn")

signal letter_typed(letter: String)

## Lit un texte à voix haute. Par défaut l'autoload Speech ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Les répliques du contexte (`intro`, `hint`, `error`, `success`).
var lines: Dictionary = {}
## L'item visé (id), "" entre deux items.
var current_id: String = ""
## Ce que l'enfant a tapé pour l'item en cours.
var typed: String = ""
## Le cadran montre les accents plutôt que les lettres.
var accents_mode: bool = false
## La case du cadran que l'aiguille montre.
var selected: int = 0

## La lettre dictée (grande livraison, docs/02) : les phrases de LetterBuilder, dont les blancs sont
## les mots à écrire. Vide hors grande livraison : le gabarit écrit alors un mot seul.
var letter: Array = []
var _letter_done_line: String = ""

var _words: Dictionary = {}  # item_id -> { "text": String, "syllables": PackedStringArray }
var _order: PackedStringArray = []
var _symbols: Array[WordLabel] = []
var _line_index: int = 0
var _revealed: int = 0
## Vrai pendant qu'une réponse se joue (réaction, relecture, indice) : les touches attendent.
var _busy: bool = false

@onready var _instruction: WordLabel = %Instruction
@onready var _letter: WordLabel = %LetterText
@onready var _paper: WordLabel = %Paper
@onready var _model: WordLabel = %Model
@onready var _hint: WordLabel = %Hint
@onready var _bubble: WordLabel = %Bubble
@onready var _ring: Control = %Ring
@onready var _center: WordLabel = %CenterLetter
@onready var _replay: WordLabel = %Replay
@onready var _accents: WordLabel = %AccentsButton
@onready var _erase: WordLabel = %Erase
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	_ring.draw.connect(_draw_needle)
	_center.resized.connect(_on_center_resized)
	_make_button(_replay, REPLAY_LABEL, replay)
	_make_button(_accents, ACCENTS_LABEL, toggle_accents)
	_make_button(_erase, ERASE_LABEL, erase)
	_leave_room_for_the_dial()
	if get_parent() == get_tree().root:
		_backdrop.visible = true
		_start_demo.call_deferred()


## La lettre et les consignes passent à la ligne avant de pousser le cadran hors de l'écran.
func _leave_room_for_the_dial() -> void:
	var layout: HBoxContainer = $Layout
	var text_column: float = get_viewport().get_visible_rect().size.x - 2.0 * WordLabel.SCREEN_MARGIN \
		- _ring.custom_minimum_size.x - layout.get_theme_constant(&"separation")
	var column: VBoxContainer = $Layout/Letter
	for label: Node in column.get_children():
		(label as WordLabel).max_width = text_column
	column.minimum_size_changed.connect(_fit_letter_height)


## Une longue lettre (dix mots, dix lignes) s'écrit plus petit, juste assez pour que la colonne
## entière (consigne, lettre, mot en cours, indices, Réécouter) tienne en hauteur à l'écran.
func _fit_letter_height() -> void:
	if not _letter.visible:
		return
	var column: VBoxContainer = $Layout/Letter
	var shown: Array[Control] = []
	for child: Node in column.get_children():
		if (child as Control).visible:
			shown.append(child as Control)
	var room: float = get_viewport().get_visible_rect().size.y - 2.0 * WordLabel.SCREEN_MARGIN \
		- column.get_theme_constant(&"separation") * (shown.size() - 1)
	for label: Control in shown:
		if label != _letter:
			room -= label.get_combined_minimum_size().y
	var fitting: int = LETTER_FONT_SIZES[-1]
	for font_size: int in LETTER_FONT_SIZES:
		if _letter.height_at(font_size) <= room:
			fitting = font_size
			break
	if fitting != _letter.font_size():
		_letter.set_font_size(fitting)


func _on_start() -> void:
	lines = _load_lines(request.context)
	_words.clear()
	_order = request.item_ids()
	for i: int in request.items.size():
		_words[_order[i]] = _word_of(request.items[i])
	accents_mode = false
	letter = []
	_letter_done_line = ""
	if request.context is Dictionary and (request.context as Dictionary).get("letter") is Array:
		letter = request.context["letter"]
		_letter_done_line = str(request.context.get("done", ""))
	_letter.visible = not letter.is_empty()
	_rebuild_ring()
	_next_item()


# --- Ce que fait l'enfant ---


## Tape un caractère (une lettre, un accent) sur la machine. Rend vrai s'il a été tapé.
func type_letter(letter: String) -> bool:
	if current_id == "" or _busy or letter.length() != 1:
		return false
	var limit: int = _text(current_id).strip_edges().length()
	if typed.length() >= limit:
		return false
	typed += letter
	# Le cadran n'a pas de touche espace : un mot de deux mots (« il faut ») prend son espace seul.
	var expected: String = _text(current_id).strip_edges()
	while typed.length() < limit and expected[typed.length()] == " ":
		typed += " "
	_refresh_paper()
	letter_typed.emit(letter)
	if typed.length() == limit:
		_submit()
	return true


## Efface la dernière lettre (`cancel`).
func erase() -> void:
	if current_id == "" or _busy or typed.is_empty():
		return
	var spaced: bool = typed.ends_with(" ")
	typed = typed.substr(0, typed.length() - 1)
	if spaced:  # l'espace entre deux mots se tape seul : il s'efface avec la lettre d'avant
		typed = typed.substr(0, typed.length() - 1)
	_refresh_paper()


## Tape la case que montre l'aiguille (`interact`).
func press_selected() -> void:
	var symbol: String = selected_symbol()
	if symbol != "":
		type_letter(symbol)


## Réécoute le mot dicté, autant de fois que l'enfant le veut.
func replay() -> void:
	if current_id == "":
		return
	await _speak(_text(current_id))


## Bascule entre le cadran des lettres et celui des accents.
func toggle_accents() -> void:
	accents_mode = not accents_mode
	selected = 0
	_rebuild_ring()


## Montre la case `index` du cadran (le stick, ou un clic).
func select(index: int) -> void:
	if _symbols.is_empty():
		return
	selected = clampi(index, 0, _symbols.size() - 1)
	_center.text = selected_symbol()
	_ring.queue_redraw()


func selected_symbol() -> String:
	if selected < 0 or selected >= _symbols.size():
		return ""
	return _symbols[selected].text


## Les caractères du cadran, dans l'ordre.
func ring_symbols() -> PackedStringArray:
	var out := PackedStringArray()
	for label: WordLabel in _symbols:
		out.append(label.text)
	return out


func instruction_text() -> String:
	return _instruction.text


## La lettre telle qu'elle est écrite pour l'instant : mots finis en clair, mot en cours en
## lettres tapées, les autres en blancs. "" hors grande livraison.
func letter_text() -> String:
	return _letter.text if _letter.visible else ""


func paper_text() -> String:
	return _paper.text


func hint_text() -> String:
	return _hint.text if _hint.visible else ""


func model_text() -> String:
	return _model.text if _model.visible else ""


func bubble_text() -> String:
	return _bubble.text


# --- Séquence de l'erreur (Exercise) ---


func _react_to_error(item_id: String) -> void:
	var reactions: Array = lines.get("error", [])
	if reactions.is_empty():
		return
	_line_index += 1
	await _say(_fill(str(reactions[(_line_index - 1) % reactions.size()]), item_id))


func _reread(item_id: String) -> void:
	await _speak(_text(item_id))


func _give_hint(item_id: String, attempt: int) -> String:
	await _say(_fill(str(lines.get("hint", "")), item_id))
	_reveal(TypewriterLogic.revealed_for(typed, _text(item_id), attempt))
	return TypewriterLogic.hint_name(attempt)


func _retry(_item_id: String) -> void:
	_clear_paper()


func _show_answer(item_id: String) -> void:
	_clear_paper()
	_hint.visible = false
	_model.text = _text(item_id)
	_model.syllables = _words[item_id]["syllables"]
	_model.colored_syllables = true
	_model.visible = true
	await _speak(_text(item_id))


func _ask_confirmation(_item_id: String) -> void:
	_clear_paper()


func _on_item_done(item_id: String) -> void:
	var cheers: Array = lines.get("success", [])
	if not cheers.is_empty():
		_line_index += 1
		await _say(_fill(str(cheers[(_line_index - 1) % cheers.size()]), item_id))
	_refresh_letter()
	await _next_item()


# --- Interne ---


func _submit() -> void:
	var flow: RetryFlow = _flows[current_id]
	var correct: bool = TypewriterLogic.matches(typed, _text(current_id))
	_busy = true
	if flow.awaiting_confirmation:
		if correct:
			await confirm_answer(current_id)
		else:
			_clear_paper()  # la recopie rate : on recommence, sans compter d'essai
	else:
		await answer(current_id, correct)
	_busy = false


func _next_item() -> void:
	current_id = ""
	for id: String in _order:
		var flow: RetryFlow = _flows[id]
		if not flow.done:
			current_id = id
			break
	if current_id == "":
		await _read_finished_letter()
		return
	_model.visible = false
	_model.colored_syllables = false
	_bubble.visible = false
	_revealed = 0
	_hint.visible = false
	_clear_paper()
	if request.help_level >= FIRST_LETTER_FROM_HELP:
		_reveal(1)
	var instruction: String = _fill(str(lines.get("intro", "")), current_id)
	_instruction.text = instruction
	_set_read_aloud_instruction(_text(current_id))
	_replay.spoken_text = _text(current_id)
	await _speak(instruction)
	await _speak(_text(current_id))


func _clear_paper() -> void:
	typed = ""
	_refresh_paper()


func _refresh_paper() -> void:
	if current_id == "":
		return
	_paper.text = TypewriterLogic.slots_text(typed, _text(current_id))
	_paper.spoken_text = _text(current_id)
	_refresh_letter()


## Redessine la lettre : le mot en cours s'écrit à sa place, les mots finis restent en clair.
## Un mot dont la réponse a été montrée n'apparaît qu'une fois recopié (flow fini).
func _refresh_letter() -> void:
	if letter.is_empty():
		return
	_letter.text = _compose_letter(false)
	_letter.spoken_text = _compose_spoken_letter()


func _compose_letter(finished: bool) -> String:
	var lines := PackedStringArray()
	for sentence: Dictionary in letter:
		var id: String = str(sentence["word_id"])
		var shown: String = ""
		if id != "":
			var flow: RetryFlow = _flows.get(id)
			if finished or (flow != null and flow.done):
				shown = _text(id)
			elif id == current_id:
				shown = TypewriterLogic.slots_text(typed, _text(id))
			else:
				shown = TypewriterLogic.slots_text("", _text(id))
		lines.append(LetterBuilder.render(sentence, shown))
	return "\n".join(lines)


## Ce que le bouton de lecture dit de la lettre : seulement les phrases dont le mot est écrit
## (lire un blanc ferait entendre « souligné »).
func _compose_spoken_letter() -> String:
	var parts := PackedStringArray()
	for sentence: Dictionary in letter:
		var id: String = str(sentence["word_id"])
		if id == "":
			parts.append(LetterBuilder.render(sentence, ""))
		else:
			var flow: RetryFlow = _flows.get(id)
			if flow != null and flow.done:
				parts.append(LetterBuilder.render(sentence, _text(id)))
	return " ".join(parts)


## Tous les mots sont écrits : la lettre finie est montrée en entier puis lue, phrase après phrase.
func _read_finished_letter() -> void:
	if letter.is_empty() or _order.is_empty():
		return
	_busy = true
	_hint.visible = false
	_model.visible = false
	_bubble.visible = false
	_paper.visible = false
	_replay.spoken_text = ""
	_letter.text = _compose_letter(true)
	var sentences := PackedStringArray()
	for sentence: Dictionary in letter:
		sentences.append(LetterBuilder.render(sentence, _text(str(sentence["word_id"])) if str(sentence["word_id"]) != "" else ""))
	_letter.spoken_text = " ".join(sentences)
	_set_read_aloud_instruction(_letter.spoken_text)
	if _letter_done_line != "":
		_instruction.text = _letter_done_line
		await _speak(_letter_done_line)
	for line: String in sentences:
		await _speak(line)
	_busy = false


func _reveal(count: int) -> void:
	_revealed = maxi(_revealed, count)
	_hint.text = TypewriterLogic.hint_pattern(_text(current_id), _revealed)
	_hint.spoken_text = _text(current_id)
	_hint.visible = true


## Le cadran : une étiquette blanche par caractère, en cercle, le premier en haut.
func _rebuild_ring() -> void:
	for label: WordLabel in _symbols:
		_ring.remove_child(label)
		label.queue_free()
	_symbols.clear()
	var chars: PackedStringArray = TypewriterLogic.ACCENTS if accents_mode else TypewriterLogic.LETTERS
	var center: Vector2 = _ring.custom_minimum_size / 2.0
	for i: int in chars.size():
		var label: WordLabel = LETTER_SCENE.instantiate() as WordLabel
		label.text = chars[i]
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_symbol_input.bind(i))
		_ring.add_child(label)
		var size: Vector2 = label.get_combined_minimum_size()
		label.size = size
		label.position = center + TypewriterLogic.position_at(i, chars.size(), DIAL_RADIUS) - size / 2.0
		_symbols.append(label)
	_accents.text = LETTERS_LABEL if accents_mode else ACCENTS_LABEL
	select(0)


func _on_center_resized() -> void:
	_center.pivot_offset = _center.size / 2.0


func _draw_needle() -> void:
	if _symbols.is_empty():
		return
	var center: Vector2 = _ring.custom_minimum_size / 2.0
	var tip: Vector2 = center + TypewriterLogic.position_at(selected, _symbols.size(), DIAL_RADIUS * 0.72)
	_ring.draw_line(center, tip, Palette.TERRACOTTA, 8.0)
	_ring.draw_circle(tip, 10.0, Palette.TERRACOTTA)


func _on_symbol_input(event: InputEvent, index: int) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked:
		select(index)
		press_selected()


func _make_button(button: WordLabel, label_text: String, action: Callable) -> void:
	button.text = label_text
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.gui_input.connect(_on_button_input.bind(action))


func _on_button_input(event: InputEvent, action: Callable) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var pressed: bool = event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")
	if clicked or pressed:
		action.call()


func _process(_delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	var index: int = TypewriterLogic.index_at(stick, _symbols.size())
	if index >= 0 and index != selected:
		select(index)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		press_selected()
	elif event.is_action_pressed(&"cancel"):
		erase()
	elif event is InputEventKey:
		# Clavier : les flèches (ou WASD) tournent l'aiguille d'un cran.
		if event.is_action_pressed(&"move_right", true) or event.is_action_pressed(&"move_back", true):
			select(TypewriterLogic.step(selected, 1, _symbols.size()))
		elif event.is_action_pressed(&"move_left", true) or event.is_action_pressed(&"move_forward", true):
			select(TypewriterLogic.step(selected, -1, _symbols.size()))
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _say(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_bubble.text = text
	_bubble.visible = true
	await _speak(text)


## Lit `text` et attend la fin de la lecture : les répliques ne se coupent pas.
func _speak(text: String) -> void:
	await speaker.call(text)


func _text(item_id: String) -> String:
	return _words[item_id]["text"]


func _fill(line: String, item_id: String) -> String:
	return line.replace("{word}", _text(item_id))


## Un item (String, ou entrée de `words` de la liste hebdo, docs/05) -> son mot.
static func _word_of(item: Variant) -> Dictionary:
	var text: String = ExerciseRequest.item_id_of(item)
	var syllables := PackedStringArray()
	if item is Dictionary:
		text = str(item.get("text", text))
		syllables = PackedStringArray(item.get("syllables", []))
	return {"text": text, "syllables": syllables}


static func _load_lines(context: Variant) -> Dictionary:
	if context is Dictionary and (context as Dictionary).has("lines"):
		return context["lines"]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_CONTEXT))
	if data is Dictionary:
		return data.get("lines", {})
	push_error("Typewriter: contexte par défaut illisible (%s)" % DEFAULT_CONTEXT)
	return {}


func _set_read_aloud_instruction(text: String) -> void:
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech == null or not is_inside_tree():
		return
	speech.call(&"speak", text)
	await SpeechWait.until_done(self, speech, SPEECH_TIMEOUT_MS)


## Scène lancée seule : un mot de démonstration, pour la jouer ou la capturer.
func _start_demo() -> void:
	start(ExerciseRequest.new("typewriter", [DEMO_WORD], 0, null, 1))
