class_name ParentSpace
extends Control
## L'espace parent (docs/06) : un petit verrou, puis « Nouvelle semaine » : coller les mots,
## choisir la règle, Préparer (découpage en syllabes), corriger la coupure d'un clic, Valider.
## Le parent ne touche jamais à un fichier (invariant n°6). Clavier + souris.
## Seconde voie (#147) : « Parler à l'assistant » : le parent décrit sa semaine, le LLM propose un
## brouillon (mots en syllabes, règle), le parent corrige avec des mots ou dit « ok ». La requête part
## d'ici seulement, en tâche de fond : l'enfant ne voit jamais cet écran et aucune tournée n'attend le LLM.

signal closed
signal suivi_requested
signal week_saved(path: String)
## Les voix de la semaine sont finies (ou on a dit pourquoi elles ne viendront pas) : `message` est affiché.
signal voices_finished(message: String)

enum Page { LOCK, ENTRY, REVIEW, DONE, SOUND, CHAT }
## Les états de la page de conversation : rien en cours, requête partie, brouillon proposé, requête de
## correction partie (le brouillon reste affiché), semaine enregistrée, pas de clé, requête en échec.
enum ChatState { IDLE, WAITING, DRAFT, CORRECTION, ACCEPTED, NO_KEY, ERROR }

## Les façons de dire « ok » (comparées sans casse ni ponctuation finale).
const OK_WORDS: PackedStringArray = ["ok", "oké", "okay", "oui", "d'accord", "c'est bon", "c'est ça", "parfait", "valide", "valider"]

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
## Le client LLM (#141) et la conversation (#146) ; les tests les remplacent.
var llm: LlmClient = null
var conversation: WeekConversation = null
## Où s'enregistre une règle nouvelle (sur la machine du parent) ; les tests ont leur dossier.
var rules_dir: String = RuleCatalog.USER_DIR
var chat_state: ChatState = ChatState.IDLE

var page: Page = Page.LOCK
var entries: Array[Dictionary] = []
var rules: Array[Dictionary] = []

var _pages: Dictionary = {}
var _lock_question: Label
var _lock_answer: LineEdit
var _lock_error: Label
var _text: TextEdit
var _first_name: LineEdit
var _rule_list: OptionButton
var _rule_explanation: Label
var _entry_error: Label
var _review_list: VBoxContainer
var _done_label: Label
var _done_ok: Button
var _voice_label: Label
var _chat_log: VBoxContainer
var _chat_draft: VBoxContainer
var _chat_status: Label
var _chat_voice: Label
var _chat_input: LineEdit
var _chat_send: Button
var _chat_ok: Button
var _chat_retry: Button


func _ready() -> void:
	theme = ParentTheme.build()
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
	_pages[Page.CHAT] = _build_chat()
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


## Le parent tape le prénom de l'enfant : il est gardé et le jeu s'en sert tout de suite.
func set_first_name(value: String) -> void:
	var state: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	if state != null:
		state.call(&"set_first_name", value)
	else:
		PostmanName.first_name = value.strip_edges()


func _first_name_in_game() -> String:
	var state: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	return str(state.get(&"first_name")) if state != null else PostmanName.first_name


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
	var rule_dirs := PackedStringArray([RuleCatalog.DIR])
	if DirAccess.dir_exists_absolute(rules_dir):
		rule_dirs.append(rules_dir)
	var report: Dictionary = await voice_generator.generate(RoundTexts.round_texts(week, rule_dirs))
	_on_voice_progress(str(report["message"]))
	voices_finished.emit(voice_message)


func _on_voice_progress(message: String) -> void:
	voice_message = message
	if _voice_label != null:
		_voice_label.text = message
	if _chat_voice != null:
		_chat_voice.text = message


# --- La semaine par la conversation (#147) ---


## Ouvre la page de conversation. Sans clé LLM : le dit en mots simples et renvoie vers la liste à taper.
func open_chat() -> void:
	if llm == null:
		llm = LlmClient.new()
	if llm.get_parent() == null:
		add_child(llm)
	if conversation == null or chat_state == ChatState.ACCEPTED:
		conversation = WeekConversation.create_default()
		_clear(_chat_log)
		_chat_voice.text = ""
	if not llm.is_available():
		chat_state = ChatState.NO_KEY
	elif chat_state == ChatState.NO_KEY or chat_state == ChatState.ACCEPTED:
		chat_state = ChatState.IDLE
	_refresh_chat()
	_show(Page.CHAT)


## Le parent parle : un message, une correction ou « ok » (qui accepte le brouillon). Rend la main
## tout de suite aux autres écrans : la requête se fait ici, en tâche de fond.
func say(text: String) -> void:
	text = text.strip_edges()
	if text == "" or conversation == null or not [ChatState.IDLE, ChatState.DRAFT].has(chat_state):
		return
	_chat_input.clear()
	var has_draft: bool = not conversation.draft().is_empty()
	if has_draft and is_ok(text):
		await accept()
		return
	_add_chat_line("Toi", text)
	conversation.parent_says(text)
	_set_chat_state(ChatState.CORRECTION if has_draft else ChatState.WAITING)
	await _ask()


## Le parent dit que le brouillon est bon (bouton ou mot) : règle, semaine, voix. Faux si rien n'a été écrit.
func accept() -> bool:
	if conversation == null or conversation.draft().is_empty() or not [ChatState.DRAFT, ChatState.IDLE].has(chat_state):
		return false
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var week: String = week_id if week_id != "" else WeekImport.iso_week(now["year"], now["month"], now["day"])
	var result: Dictionary = conversation.accept(week, Time.get_datetime_string_from_system())
	if not bool(result["ok"]):
		_set_chat_status("Je n'ai pas pu préparer la semaine : %s" % "; ".join(PackedStringArray(result["errors"])))
		return false
	var rule: Dictionary = result["rule"]
	if not rule.is_empty():
		var saved: Dictionary = RuleCatalog.save(rule, ExerciseRegistry.create_default(), RuleCatalog.DIR, rules_dir)
		if not bool(saved["ok"]):
			_set_chat_status("Je n'ai pas pu enregistrer la règle : %s" % " ".join(PackedStringArray(saved["errors"])))
			return false
	var bank: Node = word_bank if word_bank != null else get_node_or_null(^"/root/WordBank")
	var week_data: Dictionary = result["week"]
	var path: String = str(bank.call(&"save_week", week_data)) if bank != null else ""
	if path == "":
		_set_chat_status("Je n'ai pas réussi à enregistrer la liste. Réessaie en disant « ok ».")
		return false
	var state: Node = game_state if game_state != null else get_node_or_null(^"/root/GameState")
	if state != null:
		state.call(&"start_new_week")
	_add_chat_line("Toi", "ok")
	_set_chat_state(ChatState.ACCEPTED)
	_set_chat_status("C'est prêt ! La semaine commence à la tournée 1 avec ces %d mots. Je prépare les voix…" % (week_data["words"] as Array).size())
	week_saved.emit(path)
	await _prepare_voices(week_data)
	return true


## « ok », « oui », « c'est bon »… (sans casse, sans ponctuation finale).
static func is_ok(text: String) -> bool:
	var plain: String = text.strip_edges().to_lower().rstrip(" .!")
	return OK_WORDS.has(plain)


## Le texte affiché sous le brouillon : ce qui sort du catalogue, en mots (jamais une simple icône).
func draft_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var draft: Dictionary = conversation.draft() if conversation != null else {}
	var flags: Dictionary = draft.get("flags", {})
	if bool(flags.get("new_rule", false)):
		out.append("Attention : cette règle n'est pas dans le catalogue du jeu. Elle a été rédigée par l'assistant : relis-la avant de dire ok.")
		out.append("%d exemples viennent aussi de l'assistant." % (flags.get("new_items", []) as Array).size())
	return out


## Un exemple de règle sur une ligne, selon la forme de l'item.
static func example_line(item: Dictionary) -> String:
	if item.has("singular") and item.has("plural"):
		return "%s → %s" % [item["singular"], item["plural"]]
	if item.has("pronoun") and item.has("form"):
		return ConjugationChoice.phrase(item)
	var parts := PackedStringArray()
	for value: Variant in item.values():
		if value is String:
			parts.append(value)
	return " · ".join(parts)


func chat_message_count() -> int:
	return _chat_log.get_child_count()


func chat_status() -> String:
	return _chat_status.text


## Le texte du brouillon affiché, une ligne par élément (pour les tests et la relecture).
func draft_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _chat_draft.get_children():
		if child is Label:
			out.append((child as Label).text)
	return out


## Pose la question au LLM et attend sa réponse sans bloquer l'écran ; relance si la réponse est refusée.
func _ask() -> void:
	while true:
		var request: Dictionary = conversation.request()
		var result: Dictionary = await llm.chat(request["messages"], request["system"])
		if not bool(result["ok"]):
			if str(result["error"]) == "unavailable":
				_set_chat_state(ChatState.NO_KEY)
			else:
				_set_chat_state(ChatState.ERROR)
				_set_chat_status("Je n'arrive pas à joindre l'assistant (%s). Tu peux réessayer, ou écrire les mots toi-même." % str(result["error"]))
			return
		var outcome: Dictionary = conversation.receive(str(result["text"]))
		var status: String = str(outcome["status"])
		if status == "invalid":
			continue
		if status == "draft":
			_add_chat_line("Assistant", str(outcome["message"]))
			_render_draft()
			_set_chat_state(ChatState.DRAFT)
		else:
			_add_chat_line("Assistant", str(outcome["message"]))
			_set_chat_state(ChatState.DRAFT if not conversation.draft().is_empty() else ChatState.IDLE)
		return


## « Réessayer » après une erreur : renvoie la même conversation.
func retry() -> void:
	if chat_state != ChatState.ERROR:
		return
	_set_chat_state(ChatState.CORRECTION if not conversation.draft().is_empty() else ChatState.WAITING)
	await _ask()


func _set_chat_state(value: ChatState) -> void:
	chat_state = value
	_refresh_chat()


func _set_chat_status(text: String) -> void:
	_chat_status.text = text


## Le texte d'état de la page, et ce que le parent peut faire dans cet état.
func _refresh_chat() -> void:
	var has_draft: bool = conversation != null and not conversation.draft().is_empty()
	match chat_state:
		ChatState.IDLE:
			_chat_status.text = "Dis-moi sur quoi la semaine doit porter (des mots, une règle…)."
		ChatState.WAITING:
			_chat_status.text = "J'écris la liste… un instant."
		ChatState.CORRECTION:
			_chat_status.text = "Je corrige la liste… un instant."
		ChatState.DRAFT:
			_chat_status.text = "Est-ce que c'est bon ? Dis « ok », ou dis-moi ce qu'il faut changer."
		ChatState.NO_KEY:
			_chat_status.text = "Il n'y a pas de clé pour l'assistant sur cet ordinateur : je ne peux pas t'aider à préparer la liste. Tu peux écrire les mots toi-même avec « Liste à taper » : elle marche comme avant."
		ChatState.ACCEPTED, ChatState.ERROR:
			pass  # le texte est posé par celui qui change d'état
	var asking: bool = chat_state == ChatState.WAITING or chat_state == ChatState.CORRECTION
	var talking: bool = chat_state == ChatState.IDLE or chat_state == ChatState.DRAFT
	_chat_input.editable = talking
	_chat_send.disabled = not talking
	_chat_ok.disabled = not (has_draft and talking)
	_chat_retry.visible = chat_state == ChatState.ERROR
	_chat_draft.visible = has_draft and chat_state != ChatState.NO_KEY
	if asking:
		_chat_input.release_focus()


func _add_chat_line(who: String, text: String) -> void:
	var line := _label("%s : %s" % [who, text])
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_log.add_child(line)


## Le brouillon : chaque mot en syllabes, la règle et ses exemples, ce qui sort du catalogue en toutes lettres.
func _render_draft() -> void:
	_clear(_chat_draft)
	var draft: Dictionary = conversation.draft()
	_chat_draft.add_child(_label("Brouillon de la semaine"))
	for word: Dictionary in draft["words"]:
		_chat_draft.add_child(_label("%s   →   %s" % [word["text"], " · ".join(PackedStringArray(word["syllables"]))]))
	var rule_id: String = str(draft["rule_id"])
	if rule_id == "":
		_chat_draft.add_child(_label("Pas de règle cette semaine."))
	else:
		var rule: Dictionary = draft["new_rule"] if not (draft["new_rule"] as Dictionary).is_empty() else RuleCatalog.load_rule(rule_id, RuleCatalog.DIR, rules_dir)
		var title: Label = _label("Règle : %s" % rule.get("title", rule_id))
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_chat_draft.add_child(title)
		var explanation: Label = _label(str(rule.get("explanation", "")))
		explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_chat_draft.add_child(explanation)
		var items: Array = rule.get("items", [])
		for index: int in mini(items.size(), 4):
			_chat_draft.add_child(_label("   exemple : %s" % example_line(items[index])))
	for warning: String in draft_warnings():
		var flag: Label = _label(warning)
		flag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		flag.add_theme_color_override("font_color", Palette.SYLLABLE_B)
		_chat_draft.add_child(flag)


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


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
		Page.CHAT:
			if _chat_input.editable:
				_chat_input.grab_focus()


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
	column.add_child(_label("Prénom de l'enfant (le jeu s'en sert pour nommer le facteur) :"))
	_first_name = LineEdit.new()
	_first_name.custom_minimum_size = Vector2(240, 60)
	_first_name.add_theme_font_size_override("font_size", FONT_SIZE)
	_first_name.placeholder_text = "Sans prénom, le jeu dit « le facteur »"
	_first_name.text = _first_name_in_game()
	_first_name.text_changed.connect(set_first_name)
	column.add_child(_first_name)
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
	row.add_child(_button("Parler à l'assistant", func() -> void: open_chat()))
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


## La conversation (#147) : le fil, le brouillon, une ligne pour parler, « ok ».
func _build_chat() -> Control:
	var column := _column()
	column.add_child(_title("Parler à l'assistant"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var inside := _column()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_log = _column()
	inside.add_child(_chat_log)
	_chat_draft = _column()
	_chat_draft.visible = false
	inside.add_child(_chat_draft)
	scroll.add_child(inside)
	column.add_child(scroll)
	_chat_status = _label("")
	_chat_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_chat_status)
	_chat_voice = _label("")
	_chat_voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_chat_voice)
	var talk := _row()
	_chat_input = LineEdit.new()
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.custom_minimum_size = Vector2(0, 60)
	_chat_input.add_theme_font_size_override("font_size", FONT_SIZE)
	_chat_input.placeholder_text = "Cette semaine, on travaille : chapeau, gâteau…"
	_chat_input.text_submitted.connect(func(text: String) -> void: say(text))
	talk.add_child(_chat_input)
	_chat_send = _button("Envoyer", func() -> void: say(_chat_input.text))
	talk.add_child(_chat_send)
	column.add_child(talk)
	var row := _row()
	_chat_ok = _button("C'est bon (ok)", func() -> void: accept())
	row.add_child(_chat_ok)
	_chat_retry = _button("Réessayer", func() -> void: retry())
	row.add_child(_chat_retry)
	row.add_child(_button("Liste à taper", func() -> void: _show(Page.ENTRY)))
	row.add_child(_button("Retour", func() -> void: _leave_chat()))
	column.add_child(row)
	return column


func _leave_chat() -> void:
	if chat_state == ChatState.ACCEPTED:
		closed.emit()
	else:
		_show(Page.ENTRY)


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
