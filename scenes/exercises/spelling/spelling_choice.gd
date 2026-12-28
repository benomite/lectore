class_name SpellingChoice
extends Exercise
## Base des gabarits d'orthographe `odd_one_out`, `tricky_part` et `letter_stamps` (docs/02) :
## un mot de la semaine, entendu mais pas toujours écrit, et des étiquettes parmi lesquelles
## l'enfant choisit (clic, ou `interact` sur l'étiquette focalisée). La logique du mot est
## dans SpellingPuzzle ; ici, l'affichage, la voix et la séquence non punitive de l'erreur
## (réaction drôle, mot relu, indice, bonne réponse montrée puis validée).
##
## Items : des Dictionary de mot de la liste hebdo (`id`, `text`, `display`, `syllables`…).
## Répliques : le contexte de mission de la demande, sinon `default_context_path`.
## Toute consigne est lue à voix haute et confiée à ReadAloud (relue par le bouton de lecture).
## Les mauvaises graphies sonnent comme le bon mot : une étiquette de choix se lit donc comme
## le mot entier (`spoken_text`), jamais comme une graphie isolée.

## Le contexte de mission utilisé si la demande n'en porte pas.
@export_file("*.json") var default_context_path: String = ""
## La liste hebdo jouée par la démo (scène lancée seule, par exemple pour une capture).
@export_file("*.json") var demo_week_path: String = "res://data/week_sample.json"
@export var demo_item_index: int = 0
@export var demo_seed: int = 4
@export var word_label_scene: PackedScene

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## La question en cours (SpellingPuzzle.build_*).
var question: Dictionary = {}
var context_lines: Dictionary = {}

var _index: int = -1
var _item: Dictionary = {}
var _confirming: bool = false
var _busy: bool = false
var _pending_speech: PackedStringArray = []
var _choice_labels: Dictionary = {}  # texte -> WordLabel

@onready var _bubble: WordLabel = %Bubble
@onready var _prompt: WordLabel = %Prompt
@onready var _choices: HBoxContainer = %Choices
@onready var _hint: WordLabel = %Hint
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	_backdrop.color = Palette.PAPER
	_backdrop.visible = false
	for text: WordLabel in [_bubble, _prompt, _hint]:
		StableSlot.wrap([text])
	if get_parent() == get_tree().root:
		_start_demo.call_deferred()


## L'enfant choisit l'étiquette `text` (clic, `interact` sur l'étiquette focalisée, ou test).
func choose(text: String) -> void:
	if _busy or _item.is_empty() or not _choice_labels.has(text):
		return
	_busy = true
	await _on_chosen(text)
	_busy = false


## Les étiquettes proposées, dans l'ordre affiché.
func choice_texts() -> PackedStringArray:
	var out: PackedStringArray = []
	for label: Node in _choices.get_children():
		if not label.is_queued_for_deletion() and (label as WordLabel).text != "":
			out.append((label as WordLabel).text)
	return out


## Ce que montre l'étiquette de consigne (le mot à trous, le bordereau), "" si elle est cachée.
func prompt_text() -> String:
	return _prompt.text if _prompt.visible else ""


func bubble_text() -> String:
	return _bubble.text


# --- À surcharger par chaque gabarit ---


## La question de l'item (voir SpellingPuzzle) : au moins `answer`, `choices`, `full`, `spoken`.
func _make_question(_word: Dictionary, _seed: int) -> Dictionary:
	return {}


## Le texte de l'étiquette de consigne ; "" la cache (l'enfant entend le mot, ne le lit pas).
func _prompt_text() -> String:
	return ""


## Le plus large des textes que l'étiquette de consigne montrera en plus du mot entier et de son départ :
## sa place est réservée d'avance, pour que rien ne bouge quand elle se remplit.
func _widest_prompt_text() -> String:
	return ""


## Dit si l'étiquette `text` est lue comme le mot entier (graphies qui sonnent pareil).
func _choice_reads_as_word() -> bool:
	return true


## La réponse de l'enfant. Par défaut : une étiquette est la bonne ou non.
func _on_chosen(text: String) -> void:
	var id: String = str(_item["id"])
	if _confirming:
		if text == question["answer"]:
			_confirming = false
			await confirm_answer(id)
	else:
		await answer(id, text == question["answer"])


# --- Crochets d'Exercise ---


func _on_start() -> void:
	context_lines = _load_context_lines()
	_index = -1
	_present_next()


func _react_to_error(_item_id: String) -> void:
	var line: String = _pick_line("error")
	_bubble.text = line
	_say_later(line)
	var tween: Tween = create_tween()
	_bubble.pivot_offset = _bubble.size / 2.0
	tween.tween_property(_bubble, "rotation", 0.06, 0.08)
	tween.tween_property(_bubble, "rotation", -0.06, 0.12)
	tween.tween_property(_bubble, "rotation", 0.0, 0.08)


func _reread(_item_id: String) -> void:
	_say_later(str(context_lines.get("hint", "{word}")).format({"word": question["spoken"]}))


func _give_hint(_item_id: String, _attempt: int) -> String:
	var tricky_line: String = SpellingPuzzle.tricky_hint(_item)
	_hint.text = tricky_line
	_hint.visible = true
	_say_later(tricky_line)
	for decoy: String in question.get("decoys", PackedStringArray()):
		if _choice_labels.has(decoy) and _choice_labels.size() > 2:
			_remove_choice(decoy)
			return SpellingPuzzle.HINT_FEWER_DECOYS
	return SpellingPuzzle.HINT_TRICKY_LETTERS


func _retry(_item_id: String) -> void:
	_focus_first_choice()
	_flush_speech()


func _show_answer(_item_id: String) -> void:
	for text: String in _choice_labels.keys():
		if text != question["answer"]:
			_remove_choice(text)
	_show_full_word()
	_say_later(str(question["spoken"]))


func _ask_confirmation(_item_id: String) -> void:
	_confirming = true
	_focus_first_choice()
	_flush_speech()


func _on_item_done(_item_id: String) -> void:
	_show_full_word()
	var line: String = _pick_line("success")
	_bubble.text = line
	_say_later(line)
	if _index + 1 < request.items.size():
		_present_next()
	else:
		_item = {}
		_flush_speech()


# --- Interne ---


func _present_next() -> void:
	_index += 1
	if _index >= request.items.size():
		return
	var raw: Variant = request.items[_index]
	_item = raw if raw is Dictionary else {"id": str(raw), "text": str(raw)}
	_confirming = false
	var seed: int = request.seed * 31 + _index
	question = _make_question(_item, seed)
	_bubble.text = str(context_lines.get("intro", ""))
	_bubble.spoken_text = " ".join(PackedStringArray([_bubble.text, str(question["spoken"])])).strip_edges()
	_hint.visible = false
	_prompt.custom_minimum_size.x = 0.0
	for shown: String in [_prompt_text(), str(question["full"]), _widest_prompt_text()]:
		_prompt.custom_minimum_size.x = maxf(_prompt.custom_minimum_size.x, _prompt.width_for(shown))
	_set_prompt(_prompt_text())
	_fill_choices(question["choices"])
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", _bubble.spoken_text)
	_say_later(_bubble.text)
	_say_later(str(question["spoken"]))
	_flush_speech()
	_focus_first_choice()


func _set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	_prompt.text = text
	_prompt.spoken_text = str(question["spoken"])


## Le mot entier, écrit : la réponse, quand elle est trouvée ou montrée.
func _show_full_word() -> void:
	_set_prompt(str(question["full"]))


func _fill_choices(texts: PackedStringArray) -> void:
	# Libérées en fin d'image, pas tout de suite : l'étiquette cliquée est encore dans son gui_input.
	for child: Node in _choices.get_children():
		child.queue_free()
	_choice_labels.clear()
	for text: String in texts:
		var label: WordLabel = word_label_scene.instantiate() as WordLabel
		label.text = text
		if _choice_reads_as_word():
			label.spoken_text = str(question["spoken"])
		label.focus_mode = Control.FOCUS_ALL
		label.gui_input.connect(_on_choice_input.bind(label))
		label.focus_entered.connect(_on_choice_focus.bind(label, true))
		label.focus_exited.connect(_on_choice_focus.bind(label, false))
		label.mouse_entered.connect(func() -> void: PointerFrame.apply(label, true))
		label.mouse_exited.connect(func() -> void: PointerFrame.apply(label, label.has_focus()))
		_choices.add_child(label)
		_choice_labels[text] = label


func _remove_choice(text: String) -> void:
	var label: WordLabel = _choice_labels.get(text)
	_choice_labels.erase(text)
	if label != null:
		label.custom_minimum_size = label.get_combined_minimum_size()
		PointerFrame.apply(label, false)
		label.text = ""
		label.spoken_text = ""
		label.modulate.a = 0.0
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.focus_mode = Control.FOCUS_NONE


func _focus_first_choice() -> void:
	if not is_inside_tree():
		return
	for label: Node in _choices.get_children():
		if not label.is_queued_for_deletion() and (label as Control).focus_mode != Control.FOCUS_NONE:
			(label as Control).grab_focus()
			return


func _on_choice_input(event: InputEvent, label: WordLabel) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		label.accept_event()
		choose(label.text)


func _on_choice_focus(label: WordLabel, focused: bool) -> void:
	PointerFrame.apply(label, focused)


func _pick_line(kind: String) -> String:
	var lines: Array = context_lines.get(kind, [])
	if lines.is_empty():
		return ""
	var flow: RetryFlow = _flows.get(str(_item.get("id", "")))
	var n: int = flow.attempts if flow != null else 0
	return str(lines[(request.seed + _index + n) % lines.size()])


func _load_context_lines() -> Dictionary:
	var context: Variant = request.context
	if context is Dictionary and context.has("lines"):
		return context["lines"]
	if default_context_path.is_empty() or not FileAccess.file_exists(default_context_path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(default_context_path))
	return data.get("lines", {}) if data is Dictionary else {}


func _say_later(text: String) -> void:
	if not text.strip_edges().is_empty():
		_pending_speech.append(text)


## Une seule lecture par moment de jeu : deux lectures de suite se couperaient (Speech).
func _flush_speech() -> void:
	if _pending_speech.is_empty():
		return
	var text: String = " ".join(_pending_speech)
	_pending_speech.clear()
	speaker.call(text)


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)


func _start_demo() -> void:
	if request != null or demo_week_path.is_empty() or not FileAccess.file_exists(demo_week_path):
		return
	var week: Variant = JSON.parse_string(FileAccess.get_file_as_string(demo_week_path))
	if not (week is Dictionary and week.get("words", []).size() > 0):
		return
	var words: Array = week["words"]
	_backdrop.visible = true
	# Ouverte seule (démo, capture), la scène ne parle pas : pas d'appel à la synthèse du système.
	speaker = func(_text: String) -> void: pass
	start(ExerciseRequest.new(_template_id(), [words[clampi(demo_item_index, 0, words.size() - 1)]], 0, null, demo_seed))


## L'id du gabarit, pour la démo.
func _template_id() -> String:
	return ""
