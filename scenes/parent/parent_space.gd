class_name ParentSpace
extends Control
## L'espace parent (docs/06) : un petit verrou, puis « Nouvelle semaine » : coller les mots,
## choisir la règle, Préparer (découpage en syllabes), corriger la coupure d'un clic, Valider.
## Le parent ne touche jamais à un fichier (invariant n°6). Clavier + souris.

signal closed
signal suivi_requested
signal week_saved(path: String)
## Les voix de la semaine sont finies (ou on a dit pourquoi elles ne viendront pas) : `message` est affiché.
signal voices_finished(message: String)

enum Page { LOCK, ENTRY, REVIEW, DONE, SOUND }

const FONT_SIZE: int = 30
const AUDIO_SETTINGS: PackedScene = preload("res://scenes/parent/audio_settings.tscn")

## Dépendances : par défaut les autoloads ; les tests les remplacent.
var word_bank: Node = null
var game_state: Node = null
## Identifiant de la semaine écrite (« AAAA-Wss ») ; vide : celle d'aujourd'hui.
var week_id: String = ""
## Le nombre que le verrou demande ; tiré à l'ouverture, imposé par les tests.
var lock_number: int = 0
## Qui prépare les voix de la semaine (ADR 0003) : un VoiceGenerator ; les tests lui donnent un faux réseau.
var voice_generator: VoiceGenerator = null
## Ce que dit l'écran de fin sur les voix (texte simple).
var voice_message: String = ""

var page: Page = Page.LOCK
var entries: Array[Dictionary] = []
var rules: Array[Dictionary] = []

var _pages: Dictionary = {}
var _lock_question: Label
var _lock_answer: LineEdit
var _lock_error: Label
var _text: TextEdit
var _rule_list: OptionButton
var _rule_explanation: Label
var _entry_error: Label
var _review_list: VBoxContainer
var _done_label: Label
var _done_ok: Button
var _voice_label: Label


func _ready() -> void:
	rules = RuleCatalog.list()
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 240)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	add_child(margin)
	_pages[Page.LOCK] = _build_lock()
	_pages[Page.ENTRY] = _build_entry()
	_pages[Page.REVIEW] = _build_review()
	_pages[Page.DONE] = _build_done()
	_pages[Page.SOUND] = _build_sound()
	for built: Control in _pages.values():
		margin.add_child(built)
	if lock_number == 0:
		lock_number = ParentLock.number_for(int(Time.get_unix_time_from_system()))
	_lock_question.text = ParentLock.question(lock_number)
	_show(Page.LOCK)


# --- Ce que les tests (et le parent) font ---


## Répond au verrou ; vrai (et l'écran « Nouvelle semaine » s'ouvre) si c'est la bonne réponse.
func answer_lock(answer: String) -> bool:
	if not ParentLock.accepts(lock_number, answer):
		_lock_error.text = "Ce n'est pas ça. Essaie encore."
		_lock_answer.clear()
		return false
	_show(Page.ENTRY)
	return true


func set_words_text(text: String) -> void:
	_text.text = text


## Choisit la règle par son identifiant ("" : aucune).
func select_rule(rule_id: String) -> void:
	for index: int in _rule_list.item_count:
		if str(_rule_list.get_item_metadata(index)) == rule_id:
			_rule_list.select(index)
			_on_rule_selected(index)
			return


func selected_rule_id() -> String:
	return str(_rule_list.get_item_metadata(_rule_list.selected))


func rule_explanation() -> String:
	return _rule_explanation.text


## « Préparer » : découpe les mots en syllabes et passe à la vérification. Faux si la liste est vide.
func prepare() -> bool:
	var found: Array[Dictionary] = WeekEntry.prepare(_text.text)
	var problem: String = WeekEntry.problem(found)
	_entry_error.text = problem
	if problem != "":
		return false
	entries = found
	_build_review_rows()
	_show(Page.REVIEW)
	return true


## L'éditeur de syllabes du mot `index` de la vérification.
func editor(index: int) -> SyllableEditor:
	return _review_list.get_child(index).get_node("Editor") as SyllableEditor


## « Valider » : écrit la liste, la rend active (les anciens mots partent en révision) et
## la semaine repart en tournée 1. Faux si l'écriture échoue.
func validate() -> bool:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var week: String = week_id if week_id != "" else WeekImport.iso_week(now["year"], now["month"], now["day"])
	var data: Dictionary = WeekEntry.build(entries, selected_rule_id(), week, Time.get_datetime_string_from_system())
	var bank: Node = word_bank if word_bank != null else get_node_or_null(^"/root/WordBank")
	var path: String = str(bank.call(&"save_week", data)) if bank != null else ""
	if path == "":
		_done_label.text = "Je n'ai pas réussi à enregistrer la liste. Reviens en arrière et réessaie."
		_done_ok.text = "Revenir"
		_show(Page.DONE)
		return false
	var state: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	if state != null:
		state.call(&"start_new_week")
	_done_label.text = "C'est prêt ! La semaine commence à la tournée 1 avec ces %d mots." % entries.size()
	_done_ok.text = "Retour à l'écran titre"
	_voice_label.text = ""
	_show(Page.DONE)
	week_saved.emit(path)
	_prepare_voices(data)
	return true


## Prépare les voix manquantes de la semaine enregistrée. Sans clé ou en cas d'échec, la semaine reste
## enregistrée et le jeu lira avec la voix du système : seul le message change (jamais bloquant).
func _prepare_voices(week: Dictionary) -> void:
	if voice_generator == null:
		voice_generator = VoiceGenerator.new()
	if voice_generator.get_parent() == null:
		add_child(voice_generator)
	if not voice_generator.progress.is_connected(_on_voice_progress):
		voice_generator.progress.connect(_on_voice_progress)
	var report: Dictionary = await voice_generator.generate(RoundTexts.round_texts(week))
	_on_voice_progress(str(report["message"]))
	voices_finished.emit(voice_message)


func _on_voice_progress(message: String) -> void:
	voice_message = message
	if _voice_label != null:
		_voice_label.text = message


# --- Pages ---


func _show(value: Page) -> void:
	page = value
	for key: Variant in _pages:
		(_pages[key] as Control).visible = key == value
	match value:
		Page.LOCK:
			_lock_answer.grab_focus()
		Page.ENTRY:
			_text.grab_focus()


func _build_lock() -> Control:
	var column := _column()
	column.add_child(_title("Espace parent"))
	_lock_question = _label("")
	column.add_child(_lock_question)
	_lock_answer = LineEdit.new()
	_lock_answer.custom_minimum_size = Vector2(240, 60)
	_lock_answer.add_theme_font_size_override("font_size", FONT_SIZE)
	_lock_answer.text_submitted.connect(func(answer: String) -> void: answer_lock(answer))
	column.add_child(_lock_answer)
	_lock_error = _label("")
	column.add_child(_lock_error)
	var row := _row()
	row.add_child(_button("Ouvrir", func() -> void: answer_lock(_lock_answer.text)))
	row.add_child(_button("Retour", func() -> void: closed.emit()))
	column.add_child(row)
	return column


func _build_entry() -> Control:
	var column := _column()
	column.add_child(_title("Nouvelle semaine"))
	column.add_child(_label("Colle ou tape les mots de la dictée, un par ligne."))
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(0, 340)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("font_size", FONT_SIZE)
	_text.placeholder_text = "chapeau\ngâteau\ncheval\n…"
	column.add_child(_text)
	column.add_child(_label("La règle de la semaine :"))
	_rule_list = OptionButton.new()
	_rule_list.add_theme_font_size_override("font_size", FONT_SIZE)
	_rule_list.add_item("Aucune règle cette semaine")
	_rule_list.set_item_metadata(0, "")
	for rule: Dictionary in rules:
		_rule_list.add_item(str(rule["title"]))
		_rule_list.set_item_metadata(_rule_list.item_count - 1, str(rule["id"]))
	_rule_list.item_selected.connect(_on_rule_selected)
	column.add_child(_rule_list)
	_rule_explanation = _label("")
	_rule_explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_rule_explanation)
	_on_rule_selected(0)
	_entry_error = _label("")
	column.add_child(_entry_error)
	var row := _row()
	row.add_child(_button("Préparer", func() -> void: prepare()))
	row.add_child(_button("Suivi", func() -> void: suivi_requested.emit()))
	row.add_child(_button("Son", func() -> void: _show(Page.SOUND)))
	row.add_child(_button("Retour", func() -> void: closed.emit()))
	column.add_child(row)
	return column


## Réglages du son : le volume de la musique et celui des effets (docs/06 « Réglages »).
func _build_sound() -> Control:
	var column := _column()
	column.add_child(_title("Son"))
	column.add_child(AUDIO_SETTINGS.instantiate())
	column.add_child(_button("Retour", func() -> void: _show(Page.ENTRY)))
	return column


func _build_review() -> Control:
	var column := _column()
	column.add_child(_title("Vérifie les syllabes"))
	column.add_child(_label("Clique entre deux lettres pour ajouter ou retirer une coupure."))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_review_list = VBoxContainer.new()
	_review_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_review_list)
	column.add_child(scroll)
	var row := _row()
	row.add_child(_button("Valider", func() -> void: validate()))
	row.add_child(_button("Modifier la liste", func() -> void: _show(Page.ENTRY)))
	column.add_child(row)
	return column


func _build_done() -> Control:
	var column := _column()
	_done_label = _label("")
	_done_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_done_label)
	_voice_label = _label("")
	_voice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_voice_label)
	_done_ok = _button("", func() -> void: _on_done())
	column.add_child(_done_ok)
	return column


func _build_review_rows() -> void:
	for child: Node in _review_list.get_children():
		_review_list.remove_child(child)
		child.queue_free()
	for index: int in entries.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 40)
		var word := _label(str(entries[index]["text"]))
		word.custom_minimum_size = Vector2(300, 0)
		row.add_child(word)
		var syllables := SyllableEditor.new()
		syllables.name = "Editor"
		row.add_child(syllables)
		syllables.setup(entries[index]["syllables"])
		syllables.changed.connect(func(value: Array) -> void: entries[index]["syllables"] = value)
		_review_list.add_child(row)


func _on_rule_selected(index: int) -> void:
	var id: String = str(_rule_list.get_item_metadata(index))
	_rule_explanation.text = "Pas d'exercice de règle cette semaine."
	for rule: Dictionary in rules:
		if str(rule["id"]) == id:
			_rule_explanation.text = str(rule["explanation"])


func _on_done() -> void:
	if entries.is_empty() or _done_ok.text == "Revenir":
		_show(Page.REVIEW)
	else:
		closed.emit()


# --- Petits éléments ---


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	return column


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	return row


func _title(text: String) -> Label:
	var label := _label(text)
	label.add_theme_font_size_override("font_size", 52)
	return label


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", Palette.TEXT)
	return label


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 64)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(on_press)
	return button
