class_name FindAddress
extends Exercise
## Gabarit `find_address` (docs/02) : livrer = lire. L'enfant trouve la maison dont l'adresse
## est le mot demandé. Chaque item de la demande est un mot à trouver, à tour de rôle ; la rue
## montre le mot visé et quelques autres (les autres items, les intrus de la demande `decoys`),
## `MAX_ADDRESSES` maisons au plus.
##
## Textes : les répliques du contexte de mission (`request.context`, format docs/05), le
## contexte par défaut sinon. `{word}` y est remplacé par le mot visé.
## Erreur : réplique drôle, mot relu, indice (syllabes colorées, puis une maison de moins),
## nouvel essai. Au dernier essai, seule la bonne maison reste, elle est lue, et l'enfant la
## choisit lui-même pour valider.

signal house_shown(address: String)

const DEFAULT_CONTEXT: String = "res://data/contexts/poste_adresses.json"
const HOUSE: PackedScene = preload("res://scenes/ui/word_label.tscn")
## Niveau d'aide à partir duquel les syllabes sont colorées d'emblée.
const COLORED_FROM_HELP: int = 2
## Nombre maximal de maisons dans la rue : assez peu pour que chaque mot se lise en grand.
const MAX_ADDRESSES: int = 4
const HINT_COLORED: String = "colored_syllables"
const HINT_FEWER: String = "fewer_decoys"

## Lit un texte à voix haute. Par défaut l'autoload Speech ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Les répliques du contexte (`intro`, `hint`, `error`, `success`).
var lines: Dictionary = {}
## L'item visé (id), "" entre deux items.
var current_id: String = ""

var _words: Dictionary = {}  # item_id -> { "text": String, "syllables": PackedStringArray }
var _order: PackedStringArray = []
var _houses: Array[WordLabel] = []
var _last_choice: WordLabel = null
var _line_index: int = 0
## Vrai pendant qu'une réponse se joue (réaction, relecture, indice) : un autre choix attend.
var _busy: bool = false

@onready var _instruction: WordLabel = $Layout/Instruction
@onready var _street: HFlowContainer = $Layout/Street
@onready var _bubble: WordLabel = $Layout/Bubble


func _ready() -> void:
	# Ouvert seul (sans tournée), l'écran montre la rue et trois adresses d'exemple.
	if SampleWeek.is_standalone(self):
		_start_sample.call_deferred()


func _start_sample() -> void:
	if request == null:
		start(SampleWeek.request_for("find_address", 3))


func _on_start() -> void:
	lines = _load_lines(request.context)
	_words.clear()
	_order = request.item_ids()
	for i: int in request.items.size():
		_words[_order[i]] = _word_of(request.items[i])
	_next_item()


## L'enfant choisit la maison qui porte `address`.
func choose(address: String) -> void:
	if current_id == "" or _busy:
		return
	var house: WordLabel = _house(address)
	if house == null or not house.visible:
		return
	_last_choice = house
	var correct: bool = address == _text(current_id)
	var flow: RetryFlow = _flows[current_id]
	if flow.awaiting_confirmation and not correct:
		return
	_busy = true
	if flow.awaiting_confirmation:
		await confirm_answer(current_id)
	else:
		await answer(current_id, correct, address)
	_busy = false


## Les adresses des maisons visibles, dans l'ordre de la rue.
func visible_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for house: WordLabel in _houses:
		if house.visible:
			out.append(house.text)
	return out


func instruction_text() -> String:
	return _instruction.text


func bubble_text() -> String:
	return _bubble.text


func syllables_colored() -> bool:
	return not _houses.is_empty() and _houses[0].colored_syllables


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
	if attempt == 1 and not syllables_colored():
		_set_colored(true)
		return HINT_COLORED
	if _last_choice != null and _last_choice.text != _text(item_id):
		_last_choice.visible = false
		return HINT_FEWER
	return ""


func _retry(_item_id: String) -> void:
	_focus_first_house()


func _show_answer(item_id: String) -> void:
	for house: WordLabel in _houses:
		house.visible = house.text == _text(item_id)
	house_shown.emit(_text(item_id))
	await _speak(_text(item_id))


func _ask_confirmation(_item_id: String) -> void:
	_focus_first_house()


func _on_item_done(item_id: String) -> void:
	var cheers: Array = lines.get("success", [])
	if not cheers.is_empty():
		_line_index += 1
		await _say(_fill(str(cheers[(_line_index - 1) % cheers.size()]), item_id))
	await _next_item()


# --- Interne ---


func _next_item() -> void:
	current_id = ""
	for id: String in _order:
		var flow: RetryFlow = _flows[id]
		if not flow.done:
			current_id = id
			break
	if current_id == "":
		return
	_build_street(current_id)
	_set_colored(request.help_level >= COLORED_FROM_HELP)
	_last_choice = null
	var instruction: String = _fill(str(lines.get("intro", "")), current_id)
	_instruction.text = instruction
	_set_read_aloud_instruction(instruction)
	_focus_first_house()
	await _speak(instruction)


func _build_street(item_id: String) -> void:
	for house: WordLabel in _houses:
		_street.remove_child(house)
		house.queue_free()
	_houses.clear()
	var addresses: Array[Dictionary] = _streets_addresses(item_id)
	for word: Dictionary in addresses:
		var house: WordLabel = HOUSE.instantiate() as WordLabel
		house.text = word["text"]
		house.syllables = word["syllables"]
		house.focus_mode = Control.FOCUS_ALL
		house.mouse_filter = Control.MOUSE_FILTER_STOP
		house.gui_input.connect(_on_house_input.bind(house))
		_street.add_child(house)
		_houses.append(house)


## Le mot visé, plus d'autres mots (autres items, puis intrus) jusqu'à `MAX_ADDRESSES`, dans un ordre
## qui ne dépend que de la graine et de l'item : la tournée se rejoue à l'identique.
func _streets_addresses(item_id: String) -> Array[Dictionary]:
	var others: Array[Dictionary] = []
	var seen := {_text(item_id): true}
	var candidates: Array = []
	for id: String in _order:
		candidates.append(_words[id])
	for decoy: Variant in request.decoys:
		candidates.append(_word_of(decoy))
	for word: Dictionary in candidates:
		if not seen.has(word["text"]):
			seen[word["text"]] = true
			others.append(word)
	var rng := RandomNumberGenerator.new()
	rng.seed = request.seed + _order.find(item_id)
	_shuffle(rng, others)
	var addresses: Array[Dictionary] = [_words[item_id]]
	addresses.append_array(others.slice(0, MAX_ADDRESSES - 1))
	_shuffle(rng, addresses)
	return addresses


static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap


func _on_house_input(event: InputEvent, house: WordLabel) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		house.accept_event()
		choose(house.text)


func _house(address: String) -> WordLabel:
	for house: WordLabel in _houses:
		if house.text == address:
			return house
	return null


func _set_colored(on: bool) -> void:
	for house: WordLabel in _houses:
		house.colored_syllables = on


func _focus_first_house() -> void:
	if not is_inside_tree():
		return
	for house: WordLabel in _houses:
		if house.visible:
			house.grab_focus()
			return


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


## Un item (String, ou entrée de `words` de la liste hebdo, docs/05) -> son adresse.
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
	push_error("FindAddress: contexte par défaut illisible (%s)" % DEFAULT_CONTEXT)
	return {}


func _set_read_aloud_instruction(text: String) -> void:
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", text)


## Durée maximale d'attente d'une lecture : un pilote de voix muet ne bloque jamais l'exercice.
const SPEECH_TIMEOUT_MS: int = 15000


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech == null or not is_inside_tree():
		return
	speech.call(&"speak", text)
	await SpeechWait.until_done(self, speech, SPEECH_TIMEOUT_MS)
