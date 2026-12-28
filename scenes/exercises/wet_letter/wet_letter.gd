extends Exercise
## Gabarit `wet_letter` (docs/02) : « La lettre mouillée ». La pluie a effacé la fin du verbe ;
## l'enfant lit le pronom et l'infinitif, puis choisit la bonne forme conjuguée
## (« nous ___ (finir) » : finissions / finissaient / finissiez).
##
## Items : des Dictionary de ConjugationChoice.items_from_rule() (domaine `conjugaison`), un à la fois.
## Répliques : le contexte de mission de la demande, sinon `default_context_path`.
## Toute consigne est lue à voix haute et confiée à ReadAloud (relue par le bouton de lecture).
## Chaque forme est affichée avec ses syllabes colorées (invariant 5) et se lit avec son pronom.

## Le contexte de mission utilisé si la demande n'en porte pas.
@export_file("*.json") var default_context_path: String = ""
## La règle jouée par la démo (scène lancée seule, par exemple pour une capture).
@export_file("*.json") var demo_rule_path: String = ""
@export var demo_item_index: int = 4
@export var demo_seed: int = 4
@export var word_label_scene: PackedScene

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## La question en cours (ConjugationChoice.build).
var question: Dictionary = {}
var context_lines: Dictionary = {}

var _index: int = -1
var _item: Dictionary = {}
var _confirming: bool = false
var _busy: bool = false
var _pending_speech: PackedStringArray = []
var _choice_labels: Dictionary = {}  # forme -> WordLabel

@onready var _bubble: WordLabel = %Bubble
@onready var _sentence: WordLabel = %Sentence
@onready var _drops: HBoxContainer = %Drops
@onready var _choices: HBoxContainer = %Choices
@onready var _hint: WordLabel = %Hint
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	_backdrop.color = Palette.PAPER
	_backdrop.visible = false
	if get_parent() == get_tree().root:
		_start_demo.call_deferred()


## L'enfant choisit la forme `text` (clic, `interact` sur l'étiquette focalisée, ou test).
func choose(text: String) -> void:
	if _busy or _item.is_empty() or not _choice_labels.has(text):
		return
	_busy = true
	var id: String = str(_item["id"])
	if _confirming:
		if text == question["answer"]:
			_confirming = false
			await confirm_answer(id)
	else:
		await answer(id, text == question["answer"], text)
	_busy = false


## Les formes proposées, dans l'ordre affiché.
func choice_texts() -> PackedStringArray:
	var out: PackedStringArray = []
	for label: Node in _choices.get_children():
		if not label.is_queued_for_deletion():
			out.append((label as WordLabel).text)
	return out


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
	# Relue, pas écrite : l'enfant entend la bonne forme avec son pronom.
	_say_later(str(context_lines.get("hint", "{word}")).format({"word": question["phrase"]}))


func _give_hint(_item_id: String, _attempt: int) -> String:
	var lesson: String = str(question.get("lesson", ""))
	if not _hint.visible or _hint.text != lesson:
		_show_hint(lesson)
		return "rule_explanation"
	for decoy: String in question["decoys"]:
		if _choice_labels.has(decoy) and _choice_labels.size() > 2:
			_remove_choice(decoy)
			return "fewer_decoys"
	return ""


func _retry(_item_id: String) -> void:
	_focus_first_choice()
	_flush_speech()


func _show_answer(_item_id: String) -> void:
	for text: String in _choice_labels.keys():
		if text != question["answer"]:
			_remove_choice(text)
	_sentence.text = question["sentence_full"]
	_sentence.spoken_text = ""
	_say_later(question["sentence_full"])


func _ask_confirmation(_item_id: String) -> void:
	_confirming = true
	_focus_first_choice()
	_flush_speech()


func _on_item_done(_item_id: String) -> void:
	_sentence.text = question["sentence_full"]
	_sentence.spoken_text = ""
	_drops.hide()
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
	if not raw is Dictionary:
		push_error("%s : item %d n'est pas un item de règle" % [_template_id(), _index])
		return
	_item = raw
	_confirming = false
	_present(request.seed * 31 + _index)
	_bubble.text = str(context_lines.get("intro", ""))
	_sentence.text = question["sentence_blank"]
	# Le trou se lit comme la consigne, jamais avec la réponse.
	_sentence.spoken_text = question["prompt"]
	_fill_choices(question["choices"])
	var instruction: String = " ".join(PackedStringArray([_bubble.text, question["prompt"]])).strip_edges()
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", instruction)
	_say_later(instruction)
	_flush_speech()
	_focus_first_choice()


## La question de l'item en cours (`question`, avec `prompt` : ce que dit le trou) et le décor de la lettre.
func _present(seed: int) -> void:
	question = ConjugationChoice.build(_item, request.help_level, seed)
	_hint.visible = false
	if request.help_level >= 1:
		_show_explanation()
	_fill_drops()


func _show_explanation() -> void:
	_show_hint(str(_item.get("explanation", "")))


func _show_hint(text: String) -> void:
	if text.is_empty():
		return
	_hint.text = text
	_hint.visible = true
	_hint.spoken_text = text
	_say_later(text)
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)


## Quelques gouttes de pluie sur la lettre : décor, sans texte.
func _fill_drops() -> void:
	for child: Node in _drops.get_children():
		child.free()
	_drops.show()
	for i: int in 4:
		var drop := Panel.new()
		drop.custom_minimum_size = Vector2(26 + (i % 2) * 10, 34 + (i % 2) * 10)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Palette.RIVER_BLUE
		style.set_corner_radius_all(18)
		drop.add_theme_stylebox_override(&"panel", style)
		_drops.add_child(drop)


func _fill_choices(texts: PackedStringArray) -> void:
	# Libérées en fin d'image, pas tout de suite : l'étiquette cliquée est encore dans son gui_input.
	for child: Node in _choices.get_children():
		child.queue_free()
	_choice_labels.clear()
	for text: String in texts:
		var label: WordLabel = word_label_scene.instantiate() as WordLabel
		label.text = text
		label.syllables = _choice_syllables(text)
		label.colored_syllables = true
		label.spoken_text = _choice_reading(text)
		label.focus_mode = Control.FOCUS_ALL
		label.gui_input.connect(_on_choice_input.bind(label))
		label.focus_entered.connect(_on_choice_focus.bind(label, true))
		label.focus_exited.connect(_on_choice_focus.bind(label, false))
		_choices.add_child(label)
		_choice_labels[text] = label


func _choice_syllables(text: String) -> PackedStringArray:
	return ConjugationChoice.syllables_of(_item, text)


## Ce que le bouton de lecture dit d'une étiquette de choix : la forme avec son pronom (« nous finissions »).
func _choice_reading(text: String) -> String:
	return "%s %s" % [_item["pronoun"], text]


func _remove_choice(text: String) -> void:
	var label: WordLabel = _choice_labels.get(text)
	_choice_labels.erase(text)
	if label != null:
		label.hide()
		label.queue_free()


func _focus_first_choice() -> void:
	if not is_inside_tree():
		return
	for label: Node in _choices.get_children():
		if not label.is_queued_for_deletion():
			(label as Control).grab_focus()
			return


func _on_choice_input(event: InputEvent, label: WordLabel) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		label.accept_event()
		choose(label.text)


func _on_choice_focus(label: WordLabel, focused: bool) -> void:
	# Étiquette visée : léger agrandissement (docs/03 « Les mots »).
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * (1.12 if focused else 1.0)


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
	if request != null or demo_rule_path.is_empty():
		return
	var rule: Variant = JSON.parse_string(FileAccess.get_file_as_string(demo_rule_path))
	if not rule is Dictionary:
		return
	var items: Array[Dictionary] = _items_of(rule)
	if items.is_empty():
		return
	_backdrop.visible = true
	start(ExerciseRequest.new(_template_id(), [items[clampi(demo_item_index, 0, items.size() - 1)]], 0, null, demo_seed))


func _items_of(rule: Dictionary) -> Array[Dictionary]:
	return ConjugationChoice.items_from_rule(rule)


func _template_id() -> String:
	return ConjugationChoice.TEMPLATE
