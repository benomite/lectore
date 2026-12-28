class_name Typewriter
extends Exercise
## Gabarit `typewriter` (docs/02) : écrire seul. Le mot est dicté (lu à voix haute, à volonté) ;
## l'enfant l'écrit lettre à lettre sur la machine à écrire de la poste : un clavier de touches
## lisibles qui ne se chevauchent jamais, dont une touche est mise en avant. On pousse le stick (ou
## les flèches, ou WASD) pour passer à la touche voisine, `interact` (Espace) la tape, `cancel`
## (Échap) efface. Les accents sont à part, sur un deuxième clavier derrière un bouton.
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
## Touches par ligne du clavier ; chaque touche est un carré d'au moins `KEY_SIZE`. Tout le texte garde la
## taille d'une étiquette normale : la page tient en largeur (lettre au-dessus, clavier dessous), jamais réduite.
const KEY_COLUMNS: int = 13
const KEY_SIZE: Vector2 = Vector2(64.0, 64.0)
const KEY_MARGIN: Vector2 = Vector2(8.0, 4.0)
## La phrase qu'on écrit garde son étiquette pleine ; les autres restent lisibles mais s'effacent.
const QUIET_SENTENCE: Color = Color(1.0, 1.0, 1.0, 0.55)
## Poussée du stick répétée toutes les `STICK_REPEAT_SECONDS` tant qu'il reste dans le même sens.
const STICK_REPEAT_SECONDS: float = 0.3
## Les mots de la démo (scène lancée seule, par exemple pour une capture).
const DEMO_WORDS: Array[Dictionary] = [
	{"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]},
	{"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]},
	{"id": "cheval", "text": "cheval", "syllables": ["che", "val"]},
	{"id": "bateau", "text": "bateau", "syllables": ["ba", "teau"]},
	{"id": "maison", "text": "maison", "syllables": ["mai", "son"]},
]
const DEMO_LETTER_PATH: String = "res://data/letters/lettre.json"
## Durée maximale d'attente d'une lecture : un pilote de voix muet ne bloque jamais l'exercice.
const SPEECH_TIMEOUT_MS: int = 15000
const LABEL_SCENE: PackedScene = preload("res://scenes/ui/word_label.tscn")

signal letter_typed(letter: String)

## Lit un texte à voix haute. Par défaut l'autoload Speech ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Les répliques du contexte (`intro`, `hint`, `error`, `success`).
var lines: Dictionary = {}
## L'item visé (id), "" entre deux items.
var current_id: String = ""
## Ce que l'enfant a tapé pour l'item en cours.
var typed: String = ""
## Le clavier montre les accents plutôt que les lettres.
var accents_mode: bool = false
## La touche mise en avant.
var selected: int = 0
## Le curseur est descendu sous le clavier, sur « Réécouter », « Accents » ou « Effacer » : au stick
## ou aux flèches, ces trois boutons s'atteignent comme les touches, et `interact` les presse.
var cursor_on_buttons: bool = false
var button_index: int = 1

## La lettre dictée (grande livraison, docs/02) : les phrases de LetterBuilder, dont les blancs sont
## les mots à écrire. Vide hors grande livraison : le gabarit écrit alors un mot seul.
var letter: Array = []
var _letter_done_line: String = ""

var _words: Dictionary = {}  # item_id -> { "text": String, "syllables": PackedStringArray }
var _order: PackedStringArray = []
var _symbols: Array[WordLabel] = []
var _sentences: Array[WordLabel] = []
var _button_actions: Array[Callable] = []
var _stick_direction: Vector2i = Vector2i.ZERO
var _stick_wait: float = 0.0
var _line_index: int = 0
var _revealed: int = 0
## Vrai pendant qu'une réponse se joue (réaction, relecture, indice) : les touches attendent.
var _busy: bool = false

@onready var _page: Control = self as Node as Control
@onready var _instruction: WordLabel = %Instruction
@onready var _letter: VBoxContainer = %LetterSentences
@onready var _paper: WordLabel = %Paper
@onready var _model: WordLabel = %Model
@onready var _hint: WordLabel = %Hint
@onready var _bubble: WordLabel = %Bubble
@onready var _keys: GridContainer = %Keys
@onready var _replay: WordLabel = %Replay
@onready var _accents: WordLabel = %AccentsButton
@onready var _erase: WordLabel = %Erase
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	_make_button(_replay, REPLAY_LABEL, replay)
	_make_button(_accents, ACCENTS_LABEL, toggle_accents)
	_make_button(_erase, ERASE_LABEL, erase)
	var one_line: float = _hint.height_at(_hint.font_size())
	StableSlot.wrap([_hint, _model, _bubble], one_line)
	_page.resized.connect(_wrap_texts_to_the_page)
	_wrap_texts_to_the_page()
	if get_parent() == get_tree().root:
		_backdrop.visible = true
		_start_demo.call_deferred()


## Les textes passent à la ligne à la largeur de la page, jamais plus étroite que le clavier.
func _wrap_texts_to_the_page() -> void:
	var keys_width: float = KEY_COLUMNS * KEY_SIZE.x + (KEY_COLUMNS - 1) * _keys.get_theme_constant(&"h_separation")
	var width: float = maxf(_page.size.x, keys_width)
	for label: WordLabel in [_instruction, _paper, _hint, _model, _bubble, _replay, _accents, _erase] + _sentences:
		label.max_width = width
	_reserve_written_widths()


## Le papier et les phrases de la lettre gardent la largeur du mot une fois écrit, lettres espacées
## comprises : taper ou effacer une lettre ne change pas leur cadre.
func _reserve_written_widths() -> void:
	if current_id != "":
		_paper.custom_minimum_size.x = 0.0
		for shown: String in _written_forms(current_id):
			_paper.custom_minimum_size.x = maxf(_paper.custom_minimum_size.x, _paper.width_for(shown))
	for i: int in mini(_sentences.size(), letter.size()):
		var id: String = str(letter[i]["word_id"])
		if not _words.has(id):
			continue
		_sentences[i].custom_minimum_size.x = 0.0
		for shown: String in _written_forms(id):
			var sentence: String = LetterBuilder.render(letter[i], shown)
			_sentences[i].custom_minimum_size.x = maxf(_sentences[i].custom_minimum_size.x, _sentences[i].width_for(sentence))


## Les écritures possibles d'un mot sur le papier : tout en blancs, tout tapé, ou écrit en clair.
func _written_forms(item_id: String) -> PackedStringArray:
	return PackedStringArray([
		TypewriterLogic.slots_text("", _text(item_id)),
		TypewriterLogic.slots_text(_text(item_id), _text(item_id)),
		_text(item_id),
	])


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
	_rebuild_sentences()
	_paper.visible = letter.is_empty()
	_rebuild_keys()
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
	# Le clavier n'a pas de touche espace : un mot de deux mots (« il faut ») prend son espace seul.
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


## Tape la touche mise en avant (`interact`).
func press_selected() -> void:
	if cursor_on_buttons:
		_button_actions[button_index].call()
		return
	var symbol: String = selected_symbol()
	if symbol != "":
		type_letter(symbol)


## Réécoute le mot dicté, autant de fois que l'enfant le veut.
func replay() -> void:
	if current_id == "":
		return
	await _speak(_text(current_id))


## Bascule entre le clavier des lettres et celui des accents.
func toggle_accents() -> void:
	accents_mode = not accents_mode
	selected = 0
	_rebuild_keys()


## Met en avant la touche `index` (le stick, ou un clic).
func select(index: int) -> void:
	if _symbols.is_empty():
		return
	selected = clampi(index, 0, _symbols.size() - 1)
	cursor_on_buttons = false
	_show_cursor()


## Le curseur d'un cran (le stick, les flèches) : une touche voisine ; en bas du clavier, la rangée des
## boutons, d'où l'on remonte aux touches.
func move_cursor(direction: Vector2i) -> void:
	if cursor_on_buttons:
		if direction.x != 0:
			button_index = TypewriterLogic.step(button_index, direction.x, _button_actions.size())
		elif direction.y < 0:
			cursor_on_buttons = false
		_show_cursor()
	elif direction.y > 0 and selected + KEY_COLUMNS >= _symbols.size():
		cursor_on_buttons = true
		_show_cursor()
	else:
		select(TypewriterLogic.move(selected, direction, _symbols.size(), KEY_COLUMNS))


## La touche ou le bouton visé : gros cadre, plus grand, lu par le bouton de lecture.
func _show_cursor() -> void:
	for i: int in _symbols.size():
		var pointed: bool = i == selected and not cursor_on_buttons
		_symbols[i].self_modulate = Palette.OCHRE if pointed else Color.WHITE
		PointedChoices.apply(_symbols[i], pointed)
	var buttons: Array[WordLabel] = [_replay, _accents, _erase]
	for i: int in buttons.size():
		PointedChoices.apply(buttons[i], cursor_on_buttons and i == button_index)


func selected_symbol() -> String:
	if selected < 0 or selected >= _symbols.size():
		return ""
	return _symbols[selected].text


## Les caractères du clavier, dans l'ordre.
func key_symbols() -> PackedStringArray:
	var out := PackedStringArray()
	for label: WordLabel in _symbols:
		out.append(label.text)
	return out


## Les touches du clavier, dans l'ordre.
func key_labels() -> Array[WordLabel]:
	return _symbols


## Les phrases de la lettre, une étiquette chacune, dans l'ordre. Vide hors grande livraison.
func sentence_labels() -> Array[WordLabel]:
	return _sentences


func instruction_text() -> String:
	return _instruction.text


## La lettre telle qu'elle est écrite pour l'instant : mots finis en clair, mot en cours en
## lettres tapées, les autres en blancs, une phrase par ligne. "" hors grande livraison.
func letter_text() -> String:
	return "\n".join(_sentences.map(func(label: WordLabel) -> String: return label.text))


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
	_show_in_the_message_line(_model)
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
	_reserve_written_widths()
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
	for i: int in _sentences.size():
		var sentence: Dictionary = letter[i]
		var id: String = str(sentence["word_id"])
		var flow: RetryFlow = _flows.get(id)
		var written: bool = flow != null and flow.done
		var shown: String = TypewriterLogic.slots_text("", _text(id))
		if written:
			shown = _text(id)
		elif id == current_id:
			shown = TypewriterLogic.slots_text(typed, _text(id))
		_sentences[i].text = LetterBuilder.render(sentence, shown)
		_sentences[i].spoken_text = _sentences[i].text if written else _text(id)
		_focus_sentence(_sentences[i], id == current_id)


## La phrase qu'on écrit est en avant ; les autres restent lisibles, mais s'effacent.
func _focus_sentence(label: WordLabel, focused: bool) -> void:
	label.modulate = Color.WHITE if focused else QUIET_SENTENCE
	label.self_modulate = Palette.OCHRE if focused else Color.WHITE


func _rebuild_sentences() -> void:
	for label: WordLabel in _sentences:
		_letter.remove_child(label)
		label.queue_free()
	_sentences.clear()
	_letter.visible = not letter.is_empty()
	for sentence: Dictionary in letter:
		var label: WordLabel = LABEL_SCENE.instantiate() as WordLabel
		_letter.add_child(label)
		_sentences.append(label)
	_wrap_texts_to_the_page()


## Tous les mots sont écrits : la lettre finie est montrée en entier puis lue, phrase après phrase,
## la phrase lue en avant.
func _read_finished_letter() -> void:
	if letter.is_empty() or _order.is_empty():
		return
	_busy = true
	_hint.visible = false
	_model.visible = false
	_bubble.visible = false
	_replay.spoken_text = ""
	var sentences := PackedStringArray()
	for i: int in _sentences.size():
		var written: String = LetterBuilder.render(letter[i], _text(str(letter[i]["word_id"])))
		_sentences[i].text = written
		_sentences[i].spoken_text = written
		_focus_sentence(_sentences[i], false)
		sentences.append(written)
	_set_read_aloud_instruction(" ".join(sentences))
	if _letter_done_line != "":
		_instruction.text = _letter_done_line
		await _speak(_letter_done_line)
	for i: int in sentences.size():
		_focus_sentence(_sentences[i], true)
		await _speak(sentences[i])
		_focus_sentence(_sentences[i], false)
	_busy = false


func _reveal(count: int) -> void:
	_revealed = maxi(_revealed, count)
	_hint.text = TypewriterLogic.hint_pattern(_text(current_id), _revealed)
	_hint.spoken_text = _text(current_id)
	_show_in_the_message_line(_hint)


## L'indice, le modèle et la bulle partagent une seule ligne réservée : un seul s'y montre à la fois.
func _show_in_the_message_line(shown: WordLabel) -> void:
	for label: WordLabel in [_hint, _model, _bubble]:
		label.visible = label == shown


## Le clavier : une étiquette blanche par caractère, rangée par lignes de `KEY_COLUMNS` touches.
## Une touche est un carré d'au moins `KEY_SIZE`, à la taille d'une étiquette normale : deux touches ne se chevauchent jamais.
func _rebuild_keys() -> void:
	for label: WordLabel in _symbols:
		_keys.remove_child(label)
		label.queue_free()
	_symbols.clear()
	_keys.columns = KEY_COLUMNS
	var chars: PackedStringArray = TypewriterLogic.ACCENTS if accents_mode else TypewriterLogic.LETTERS
	for i: int in chars.size():
		var label: WordLabel = LABEL_SCENE.instantiate() as WordLabel
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_symbol_input.bind(i))
		label.mouse_entered.connect(select.bind(i))
		label.custom_minimum_size = KEY_SIZE
		_keys.add_child(label)
		var frame: StyleBoxFlat = label.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
		frame.content_margin_left = KEY_MARGIN.x
		frame.content_margin_right = KEY_MARGIN.x
		frame.content_margin_top = KEY_MARGIN.y
		frame.content_margin_bottom = KEY_MARGIN.y
		label.add_theme_stylebox_override(&"panel", frame)
		label.text = chars[i]
		_symbols.append(label)
	_accents.text = LETTERS_LABEL if accents_mode else ACCENTS_LABEL
	select(0)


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
	var index: int = _button_actions.size()
	_button_actions.append(action)
	button.mouse_entered.connect(func() -> void:
		cursor_on_buttons = true
		button_index = index
		_show_cursor())


func _on_button_input(event: InputEvent, action: Callable) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var pressed: bool = event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")
	if clicked or pressed:
		action.call()


func _process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	_push_stick(TypewriterLogic.direction_of(stick), delta)


## Un cran à chaque poussée du stick, répété tant qu'il reste poussé dans le même sens.
func _push_stick(direction: Vector2i, delta: float) -> void:
	if direction == Vector2i.ZERO:
		_stick_direction = direction
		return
	_stick_wait -= delta
	if direction != _stick_direction or _stick_wait <= 0.0:
		_stick_direction = direction
		_stick_wait = STICK_REPEAT_SECONDS
		move_cursor(direction)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		press_selected()
	elif event.is_action_pressed(&"cancel"):
		erase()
	elif event is InputEventKey:
		var direction: Vector2i = _arrow_direction(event)
		if direction == Vector2i.ZERO:
			return
		move_cursor(direction)
	else:
		return
	get_viewport().set_input_as_handled()


## Les flèches (ou WASD) : le sens d'une touche de déplacement pressée (répétée si on la tient).
static func _arrow_direction(event: InputEvent) -> Vector2i:
	if event.is_action_pressed(&"move_right", true):
		return Vector2i.RIGHT
	if event.is_action_pressed(&"move_left", true):
		return Vector2i.LEFT
	if event.is_action_pressed(&"move_back", true):
		return Vector2i.DOWN
	if event.is_action_pressed(&"move_forward", true):
		return Vector2i.UP
	return Vector2i.ZERO


func _say(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_bubble.text = text
	_show_in_the_message_line(_bubble)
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


## Scène lancée seule : une lettre de démonstration, pour la jouer ou la capturer.
func _start_demo() -> void:
	var letter_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DEMO_LETTER_PATH))
	var context := {"lines": _load_lines(null), "letter": LetterBuilder.sentences(letter_data, DEMO_WORDS), "done": letter_data["done"]}
	start(ExerciseRequest.new("typewriter", DEMO_WORDS, 0, context, 1))
