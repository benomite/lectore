extends Exercise
## Gabarit `parcel_count` (docs/02) : « Un ou plusieurs colis ». Des colis sont posés au guichet ;
## l'enfant lit la phrase à trou et choisit l'étiquette du nom au bon nombre
## (« Le facteur livre 3 ___. » : bateau / bateaux / bateaus).
##
## Items : des Dictionary de PluralChoice.items_from_rule() (règle `pluriel_s_x`), un à la fois.
## Répliques : le contexte de mission de la demande, sinon `default_context_path`.
## Toute consigne est lue à voix haute et confiée à ReadAloud (relue par le bouton de lecture).

## Le contexte de mission utilisé si la demande n'en porte pas.
@export_file("*.json") var default_context_path: String = ""
## La règle jouée par la démo (scène lancée seule, par exemple pour une capture).
@export_file("*.json") var demo_rule_path: String = ""
@export var demo_item_index: int = 6
@export var demo_seed: int = 4
@export var word_label_scene: PackedScene

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## La question en cours (PluralChoice.build).
var question: Dictionary = {}
var context_lines: Dictionary = {}

var _index: int = -1
var _item: Dictionary = {}
var _confirming: bool = false
var _busy: bool = false
var _pending_speech: PackedStringArray = []
var _choice_labels: Dictionary = {}  # texte -> WordLabel

@onready var _bubble: WordLabel = %Bubble
@onready var _sentence: WordLabel = %Sentence
@onready var _parcels: HBoxContainer = %Parcels
@onready var _choices: HBoxContainer = %Choices
@onready var _hint: WordLabel = %Hint
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	_backdrop.color = Palette.PAPER
	_backdrop.visible = false
	if get_parent() == get_tree().root:
		_start_demo.call_deferred()


## L'enfant choisit l'étiquette `text` (clic, `interact` sur l'étiquette focalisée, ou test).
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


## Les étiquettes proposées, dans l'ordre affiché.
func choice_texts() -> PackedStringArray:
	return PackedStringArray(_choice_labels.keys())


func choice_label(text: String) -> WordLabel:
	return _choice_labels.get(text)


func parcel_count() -> int:
	return _parcels.get_child_count()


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
	# Relu, pas écrit : le son ne trahit pas la terminaison muette.
	_say_later(str(context_lines.get("hint", "{word}")).format({"word": question["phrase"]}))


func _give_hint(_item_id: String, attempt: int) -> String:
	if attempt <= 1 or _hint.is_concealed():
		_show_explanation()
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
	_say_later(question["sentence_full"])


func _ask_confirmation(_item_id: String) -> void:
	_confirming = true
	_focus_first_choice()
	_flush_speech()


func _on_item_done(_item_id: String) -> void:
	_sentence.text = question["sentence_full"]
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
		push_error("parcel_count : item %d n'est pas un item de règle (PluralChoice.items_from_rule)" % _index)
		return
	_item = raw
	_confirming = false
	var seed: int = request.seed * 31 + _index
	question = PluralChoice.build(_item, PluralChoice.pick_count(seed), request.help_level, seed)
	_bubble.text = str(context_lines.get("intro", ""))
	_sentence.text = question["sentence_blank"]
	_hint.conceal()
	if request.help_level >= 1:
		_show_explanation()
	_fill_parcels(int(question["count"]))
	_fill_choices(question["choices"])
	var instruction: String = " ".join(PackedStringArray([_bubble.text, question["sentence_full"]])).strip_edges()
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", instruction)
	_say_later(instruction)
	_flush_speech()
	_focus_first_choice()


func _show_explanation() -> void:
	var text: String = str(_item.get("explanation", ""))
	if text.is_empty():
		return
	_hint.reveal(text)
	_say_later(text)


func _fill_parcels(count: int) -> void:
	for child: Node in _parcels.get_children():
		child.free()
	for i: int in count:
		_parcels.add_child(_make_parcel())


func _make_parcel() -> Control:
	var box := Panel.new()
	box.custom_minimum_size = Vector2(110, 90)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.OCHRE
	style.border_color = Palette.SEPIA
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	box.add_theme_stylebox_override(&"panel", style)
	var ribbon := ColorRect.new()
	ribbon.color = Palette.TERRACOTTA
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.anchor_left = 0.5
	ribbon.anchor_right = 0.5
	ribbon.anchor_bottom = 1.0
	ribbon.offset_left = -7
	ribbon.offset_right = 7
	box.add_child(ribbon)
	return box


func _fill_choices(texts: PackedStringArray) -> void:
	# Libérées en fin d'image, pas tout de suite : l'étiquette cliquée est encore dans son gui_input.
	for child: Node in _choices.get_children():
		child.queue_free()
	_choice_labels.clear()
	for text: String in texts:
		var label: WordLabel = word_label_scene.instantiate() as WordLabel
		label.text = text
		PointedChoices.attach(label, _on_choice_chosen)
		_choices.add_child(label)
		_choice_labels[text] = label
	_link_focus()


func _remove_choice(text: String) -> void:
	var label: WordLabel = _choice_labels.get(text)
	_choice_labels.erase(text)
	if label != null:
		PointedChoices.vacate(label)
		_link_focus()


func _focus_first_choice() -> void:
	if not is_inside_tree():
		return
	for label: WordLabel in _standing_choices():
		label.grab_focus()
		return


func _standing_choices() -> Array[WordLabel]:
	var standing: Array[WordLabel] = []
	for label: WordLabel in _choice_labels.values():
		standing.append(label)
	return standing


func _link_focus() -> void:
	if is_inside_tree():
		PointedChoices.chain(_standing_choices())


func _on_choice_chosen(label: WordLabel) -> void:
	choose(label.text)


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
	var items: Array[Dictionary] = PluralChoice.items_from_rule(rule)
	if items.is_empty():
		return
	_backdrop.visible = true
	start(ExerciseRequest.new("parcel_count", [items[clampi(demo_item_index, 0, items.size() - 1)]], 0, null, demo_seed))
