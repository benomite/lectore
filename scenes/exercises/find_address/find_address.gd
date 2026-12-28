class_name FindAddress
extends Exercise
## Gabarit `find_address` (docs/02) : livrer = lire. L'enfant trouve la maison dont l'adresse
## est le mot demandé. Chaque item de la demande est un mot à trouver, à tour de rôle ; la rue
## de chaque item porte son mot et les intrus de sa famille, tirés des `decoys` de la demande.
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
	_bubble.conceal()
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
	var house: WordLabel = house_label(address)
	if house == null or PointedChoices.is_vacated(house):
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
		if not PointedChoices.is_vacated(house):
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
		_vacate(_last_choice)
		return HINT_FEWER
	return ""


func _retry(_item_id: String) -> void:
	_focus_first_house()


func _show_answer(item_id: String) -> void:
	for house: WordLabel in _houses:
		if house.text != _text(item_id):
			_vacate(house)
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
	_build_street()
	_set_colored(request.help_level >= COLORED_FROM_HELP)
	_last_choice = null
	var instruction: String = _fill(str(lines.get("intro", "")), current_id)
	_instruction.text = instruction
	_set_read_aloud_instruction(instruction)
	_focus_first_house()
	await _speak(instruction)


func _build_street() -> void:
	for house: WordLabel in _houses:
		_street.remove_child(house)
		house.queue_free()
	_houses.clear()
	var addresses: Array[Dictionary] = [_words[current_id]]
	var other_words: Array = request.decoys.filter(func(decoy: Variant) -> bool: return _word_of(decoy)["text"] != _text(current_id))
	for decoy: Variant in WordKinship.closest(_text(current_id), other_words, RoundBuilder.DELIVERY_DECOYS):
		addresses.append(_word_of(decoy))
	# Même graine, même rue : la tournée se rejoue à l'identique.
	var rng := RandomNumberGenerator.new()
	rng.seed = request.seed
	for i: int in range(addresses.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Dictionary = addresses[i]
		addresses[i] = addresses[j]
		addresses[j] = swap
	for word: Dictionary in addresses:
		var house: WordLabel = HOUSE.instantiate() as WordLabel
		house.text = word["text"]
		house.syllables = word["syllables"]
		PointedChoices.attach(house, _on_house_chosen)
		_street.add_child(house)
		_houses.append(house)
	_link_focus()


func _on_house_chosen(house: WordLabel) -> void:
	choose(house.text)


func _vacate(house: WordLabel) -> void:
	PointedChoices.vacate(house)
	_link_focus()


func _link_focus() -> void:
	if is_inside_tree():
		PointedChoices.chain(_standing_houses())


func _standing_houses() -> Array[WordLabel]:
	var standing: Array[WordLabel] = []
	for house: WordLabel in _houses:
		if not PointedChoices.is_vacated(house):
			standing.append(house)
	return standing


func house_label(address: String) -> WordLabel:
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
	for house: WordLabel in _standing_houses():
		house.grab_focus()
		return


func _say(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_bubble.reveal(text)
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
		return PostmanName.fill_data(data.get("lines", {}))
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
