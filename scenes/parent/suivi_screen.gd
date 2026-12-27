class_name SuiviScreen
extends Control
## Écran parent « Suivi » (docs/06), direction B « le carnet de la semaine » (docs/captures/56/direction.md) :
## barre du haut, colonne des semaines à gauche, la semaine choisie à droite (cartes de chiffres, cadre
## de la règle de conjugaison jouée, tableau des mots, ceux qui résistent en haut). Les données viennent de ParentReport, nourri des
## fiches de Progress et de l'historique de GameState. Clavier : flèches haut/bas pour les semaines,
## Échap pour revenir ; souris : un clic sur une semaine, sur « Retour ».

signal back_requested

const STAGE_NAMES: Dictionary = {
	"hear": "entend", "recognize": "reconnaît", "rebuild": "recompose", "write": "écrit seul", "mastered": "acquis",
}
const STATUS_NAMES: Dictionary = {
	ParentReport.RESISTING: "résiste", ParentReport.IN_PROGRESS: "en cours", ParentReport.ACQUIRED: "acquis",
}
const STATUS_ORDER: Array[String] = [ParentReport.RESISTING, ParentReport.IN_PROGRESS, ParentReport.ACQUIRED]
const STATUS_TEXT: Dictionary = {
	ParentReport.RESISTING: Color("#A4492F"), ParentReport.IN_PROGRESS: Color("#7A5410"), ParentReport.ACQUIRED: Color("#2E6B3A"),
}
const STATUS_FILL: Dictionary = {
	ParentReport.RESISTING: Color("#F6D9D0"), ParentReport.IN_PROGRESS: Color("#F8E7C2"), ParentReport.ACQUIRED: Color("#DCEBD9"),
}
const STATUS_BAR: Dictionary = {
	ParentReport.RESISTING: Palette.TERRACOTTA, ParentReport.IN_PROGRESS: Palette.OCHRE, ParentReport.ACQUIRED: Palette.SYLLABLE_A,
}
const EMPTY_TEXT: String = "Pas encore de tournée cette semaine"
const NO_WEEK_TEXT: String = "Pas encore de semaine enregistrée"
const NO_WORD_TEXT: String = "Aucun mot à suivre cette semaine"
const RULE_FIRST_TRY_TEXT: String = "Trouvées du premier coup"
const RULE_AFTER_HINT_TEXT: String = "Trouvées après un indice"
## Nombre de « dernières fois » montrées par mot.
const MARKS_MAX: int = 4

## Sources des données ; par défaut les autoloads (injectables pour les tests).
var word_bank: Node = null
var progress: Node = null
var game_state: Node = null

var weeks: Array[Dictionary] = []
var selected: int = 0

var _rows: Array[Dictionary] = []
var _back: Button = null
var _week_column: VBoxContainer = null
var _week_buttons: Array[Button] = []
var _detail: VBoxContainer = null
var _built: bool = false


func _ready() -> void:
	_build()


## Montre l'écran avec les données du moment ; le focus va sur « Retour ».
func open() -> void:
	refresh()
	visible = true
	if is_inside_tree():
		_back.grab_focus()


## Relit les sources et redessine ; la semaine en cours est choisie.
func refresh() -> void:
	_build()
	weeks = ParentReport.weekly_totals(_history(), _current_week())
	selected = 0
	_draw_weeks()
	_draw_detail()


func select_week(index: int) -> void:
	if weeks.is_empty():
		return
	selected = clampi(index, 0, weeks.size() - 1)
	_draw_weeks()
	_draw_detail()


func back_button() -> Button:
	return _back


func week_buttons() -> Array[Button]:
	return _week_buttons


## Les mots affichés pour un état (ParentReport.RESISTING…), dans l'ordre des lignes.
func displayed_words(status: String) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in _rows:
		if row["status"] == status:
			out.append(row["id"])
	return out


## Vrai si la semaine choisie montre une phrase à la place du tableau.
func shows_empty_state() -> bool:
	return _detail != null and _detail.has_node("Empty")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
	elif event.is_action_pressed(&"ui_down"):
		get_viewport().set_input_as_handled()
		select_week(selected + 1)
	elif event.is_action_pressed(&"ui_up"):
		get_viewport().set_input_as_handled()
		select_week(selected - 1)


## Les marques des dernières fois, de la plus ancienne à la plus récente : « ✓ » réussi du premier coup,
## « ✗ » sinon (raté, ou réussi après plusieurs essais).
static func recent_marks(record: Dictionary) -> Array[String]:
	var history: Variant = record.get("history", [])
	var marks: Array[String] = []
	if not history is Array:
		return marks
	for entry: Variant in history.slice(maxi(history.size() - MARKS_MAX, 0)):
		if entry is Dictionary:
			marks.append("✓" if entry.get("success", false) == true and int(entry.get("attempts", 1)) <= 1 else "✗")
	return marks


## « 2026-W51 » → « Semaine 51 ».
static func week_title(week: String) -> String:
	var parts: PackedStringArray = week.split("-W")
	return "Semaine %d" % int(parts[1]) if parts.size() == 2 else week


static func minutes_text(duration_s: float) -> String:
	return "%d min" % int(round(duration_s / 60.0))


static func rounds_text(rounds: int) -> String:
	return "%d tournée%s" % [rounds, "s" if rounds > 1 else ""]


func _bank() -> Node:
	return word_bank if word_bank != null else get_node_or_null("/root/WordBank")


func _progress() -> Node:
	return progress if progress != null else get_node_or_null("/root/Progress")


func _state() -> Node:
	return game_state if game_state != null else get_node_or_null("/root/GameState")


func _history() -> Array:
	var state: Node = _state()
	if state == null:
		return []
	return state.call(&"history")


func _current_week() -> String:
	var bank: Node = _bank()
	return str(bank.get(&"week")) if bank != null else ""


func _records() -> Dictionary:
	var prog: Node = _progress()
	var words: Variant = prog.get(&"words") if prog != null else {}
	return words if words is Dictionary else {}


## Les mots de la semaine choisie : la liste en cours, ou les mots joués cette semaine-là (sans les
## items de la règle, qui ont leur propre cadre).
func _week_word_ids(week: String) -> Array:
	var bank: Node = _bank()
	var ids: Array = []
	if week == _current_week() and bank != null:
		for word: Variant in bank.get(&"words"):
			ids.append(str(word["id"]))
		return ids
	var rule_items: Dictionary = ParentReport.rule_labels(_week_rule(week))
	for entry: Dictionary in _week_rounds(week):
		for id: Variant in entry.get("words", []):
			if not ids.has(str(id)) and not rule_items.has(str(id)):
				ids.append(str(id))
	return ids


func _word_text(id: String) -> String:
	var bank: Node = _bank()
	var word: Variant = bank.call(&"get_word", id) if bank != null else {}
	return str(word.get("text", id)) if word is Dictionary and not word.is_empty() else id


## Les tournées jouées la semaine `week`, dans l'ordre.
func _week_rounds(week: String) -> Array:
	return _history().filter(func(entry: Variant) -> bool: return entry is Dictionary and str(entry.get("week", "")) == week)


## La règle du catalogue que les tournées de la semaine ont jouée ; {} sans règle.
func _week_rule(week: String) -> Dictionary:
	var known: Array = RuleCatalog.list().map(func(rule: Dictionary) -> String: return rule["id"])
	for entry: Dictionary in _week_rounds(week):
		var plan_data: Variant = entry.get("plan", {})
		for delivery: Variant in (plan_data as Dictionary).get("deliveries", []) if plan_data is Dictionary else []:
			for id: Variant in (delivery as Dictionary).get("items", []):
				if known.has(str(id)):
					return RuleCatalog.load_rule(str(id))
	return {}


## Les résultats de la semaine `week`, dans l'ordre de jeu.
func _week_results(week: String) -> Array:
	var out: Array = []
	for entry: Dictionary in _week_rounds(week):
		out.append_array(entry.get("results", []))
	return out


## Les rapports d'une semaine, triés : ceux qui résistent d'abord, puis en cours, puis acquis.
func _week_report(week: String) -> Array[Dictionary]:
	var reports: Array[Dictionary] = ParentReport.week_words(_week_word_ids(week), _records())
	var out: Array[Dictionary] = []
	for status: String in STATUS_ORDER:
		for report: Dictionary in reports:
			if report["status"] == status:
				out.append(report)
	return out


# --- dessin -----------------------------------------------------------------------------------

func _build() -> void:
	if _built:
		return
	_built = true
	theme = ParentTheme.build()
	var paper := ColorRect.new()
	paper.color = Palette.PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_top_bar())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	side.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.55), 0, 0))
	body.add_child(side)
	var side_margin := _margin(14, 16)
	side.add_child(side_margin)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 10)
	side_margin.add_child(side_box)
	var heading := Label.new()
	heading.text = "SEMAINES"
	heading.add_theme_color_override("font_color", Palette.SEPIA)
	side_box.add_child(heading)
	_week_column = VBoxContainer.new()
	_week_column.add_theme_constant_override("separation", 8)
	side_box.add_child(_week_column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var detail_margin := _margin(24, 20)
	detail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(detail_margin)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 16)
	detail_margin.add_child(_detail)


func _top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.7), 0, 0))
	var margin := _margin(16, 12)
	bar.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	margin.add_child(row)
	_back = Button.new()
	_back.text = "← Retour"
	_back.focus_mode = Control.FOCUS_ALL
	_back.pressed.connect(func() -> void: back_requested.emit())
	row.add_child(_back)
	var title := Label.new()
	title.text = "Suivi"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Palette.TEXT)
	row.add_child(title)
	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(filler)
	var space := Label.new()
	space.text = "Espace parent"
	space.add_theme_color_override("font_color", Palette.TEXT)
	row.add_child(space)
	return bar


func _draw_weeks() -> void:
	for child: Node in _week_column.get_children():
		_week_column.remove_child(child)
		# Pas `free()` : un clic sur une semaine nous appelle depuis le signal du bouton.
		child.queue_free()
	_week_buttons.clear()
	var records: Dictionary = _records()
	for i: int in weeks.size():
		var total: Dictionary = weeks[i]
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = i == selected
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size = Vector2(0, 112)
		button.pressed.connect(select_week.bind(i))
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.offset_left = 10
		box.offset_right = -10
		box.offset_top = 6
		box.offset_bottom = -6
		box.add_theme_constant_override("separation", 3)
		var title := Label.new()
		title.text = week_title(total["week"]) + (" · en cours" if total["week"] == _current_week() else "")
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_color_override("font_color", Palette.TEXT)
		box.add_child(title)
		box.add_child(_share_bar(ParentReport.week_words(_week_word_ids(total["week"]), records)))
		var sub := Label.new()
		sub.text = "%s · %s" % [rounds_text(total["rounds"]), minutes_text(total["duration_s"])]
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.add_theme_color_override("font_color", Palette.TEXT)
		box.add_child(sub)
		button.add_child(box)
		_week_column.add_child(button)
		_week_buttons.append(button)


## La barre en trois couleurs : part des mots acquis, en cours, qui résistent.
func _share_bar(reports: Array[Dictionary]) -> Control:
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_constant_override("separation", 0)
	for status: String in [ParentReport.ACQUIRED, ParentReport.IN_PROGRESS, ParentReport.RESISTING]:
		var count: int = reports.filter(func(r: Dictionary) -> bool: return r["status"] == status).size()
		if count == 0:
			continue
		var part := ColorRect.new()
		part.color = STATUS_BAR[status]
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_stretch_ratio = float(count)
		bar.add_child(part)
	return bar


func _draw_detail() -> void:
	for child: Node in _detail.get_children():
		_detail.remove_child(child)
		child.free()
	_rows.clear()
	if weeks.is_empty():
		_detail.add_child(_empty_state(NO_WEEK_TEXT))
		return
	var total: Dictionary = weeks[selected]
	if total["rounds"] == 0:
		_detail.add_child(_empty_state(EMPTY_TEXT))
		return
	var reports: Array[Dictionary] = _week_report(total["week"])
	var counts: Dictionary = {}
	for status: String in STATUS_ORDER:
		counts[status] = reports.filter(func(r: Dictionary) -> bool: return r["status"] == status).size()
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	_detail.add_child(cards)
	cards.add_child(_card(str(counts[ParentReport.ACQUIRED]), "acquis", STATUS_TEXT[ParentReport.ACQUIRED]))
	cards.add_child(_card(str(counts[ParentReport.IN_PROGRESS]), "en cours", STATUS_TEXT[ParentReport.IN_PROGRESS]))
	cards.add_child(_card(str(counts[ParentReport.RESISTING]), "résistent", STATUS_TEXT[ParentReport.RESISTING]))
	cards.add_child(_card(str(total["rounds"]), "tournées", Palette.TEXT))
	cards.add_child(_card(minutes_text(total["duration_s"]), "jouées", Palette.TEXT))
	if reports.is_empty():
		_detail.add_child(_empty_state(NO_WORD_TEXT))
		return
	var rule: Dictionary = _week_rule(total["week"])
	var rule_report: Dictionary = ParentReport.rule_report(rule, _week_results(total["week"]))
	if not (rule_report["first_try"] as Array).is_empty() or not (rule_report["after_hint"] as Array).is_empty():
		_detail.add_child(_rule_panel(str(rule.get("title", "")), rule_report))
	_detail.add_child(_table(reports))


func _empty_state(sentence: String) -> Control:
	var empty := PanelContainer.new()
	empty.name = "Empty"
	empty.add_theme_stylebox_override("panel", _box(Palette.LABEL_BG, 12, 24))
	var text := Label.new()
	text.text = sentence
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty.add_child(text)
	return empty


func _card(value: String, caption: String, color: Color) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Palette.LABEL_BG, 12, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	var big := Label.new()
	big.text = value
	big.add_theme_font_size_override("font_size", 40)
	big.add_theme_color_override("font_color", color)
	box.add_child(big)
	var small := Label.new()
	small.text = caption
	small.add_theme_color_override("font_color", Palette.TEXT)
	box.add_child(small)
	return panel


## Le cadre de la règle : les formes trouvées du premier coup, puis celles trouvées après un indice.
func _rule_panel(title: String, rule_report: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Rule"
	panel.add_theme_stylebox_override("panel", _box(Palette.LABEL_BG, 12, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var heading := Label.new()
	heading.text = "Règle : %s" % title
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", Palette.TEXT)
	box.add_child(heading)
	box.add_child(_rule_forms(RULE_FIRST_TRY_TEXT, rule_report["first_try"], ParentReport.ACQUIRED))
	box.add_child(_rule_forms(RULE_AFTER_HINT_TEXT, rule_report["after_hint"], ParentReport.IN_PROGRESS))
	return panel


func _rule_forms(caption: String, forms: Array[String], status: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var label := Label.new()
	label.text = "%s : %d" % [caption, forms.size()]
	label.add_theme_color_override("font_color", Palette.SEPIA)
	box.add_child(label)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	box.add_child(row)
	for form: String in forms:
		row.add_child(_tag(form, status))
	return box


## Une petite étiquette aux couleurs d'un état (ParentReport.RESISTING…).
func _tag(text: String, status: String) -> Control:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", _box(STATUS_FILL[status], 6, 0, 8, 2))
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", STATUS_TEXT[status])
	tag.add_child(label)
	return tag


func _table(reports: Array[Dictionary]) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Table"
	panel.add_theme_stylebox_override("panel", _box(Palette.LABEL_BG, 12, 0))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	var margin := _margin(14, 10)
	margin.add_child(grid)
	panel.add_child(margin)
	for head: String in ["Mot", "État", "Étape", "Dernières fois", "Erreurs typiques"]:
		var label := Label.new()
		label.text = head
		label.add_theme_color_override("font_color", Palette.SEPIA)
		grid.add_child(label)
	var records: Dictionary = _records()
	for report: Dictionary in reports:
		var id: String = report["id"]
		var record: Dictionary = records.get(id, {})
		_rows.append({"id": id, "status": report["status"]})
		var word := Label.new()
		word.text = _word_text(id)
		word.add_theme_color_override("font_color", Palette.TEXT)
		grid.add_child(word)
		grid.add_child(_pill(report["status"]))
		grid.add_child(_stage(report["stage"]))
		grid.add_child(_marks(record, report["first_try_dates"]))
		grid.add_child(_errors(report["errors"]))
	return panel


func _pill(status: String) -> Control:
	var wrap := HBoxContainer.new()
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _box(STATUS_FILL[status], 12, 0, 10, 2))
	var label := Label.new()
	label.text = STATUS_NAMES[status]
	label.add_theme_color_override("font_color", STATUS_TEXT[status])
	pill.add_child(label)
	wrap.add_child(pill)
	return wrap


func _stage(stage: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var filled: int = WordProgress.stage_rank(stage) + 1
	var dots := Label.new()
	dots.text = "●".repeat(filled) + "○".repeat(WordProgress.STAGES.size() - filled)
	dots.add_theme_color_override("font_color", Palette.RIVER_BLUE)
	row.add_child(dots)
	var name_label := Label.new()
	name_label.text = STAGE_NAMES.get(stage, stage)
	name_label.add_theme_color_override("font_color", Palette.TEXT)
	row.add_child(name_label)
	return row


func _marks(record: Dictionary, first_try_dates: Array[String]) -> Control:
	var label := Label.new()
	var marks: Array[String] = recent_marks(record)
	label.text = " ".join(marks) if not marks.is_empty() else "—"
	label.add_theme_color_override("font_color", Palette.SYLLABLE_A)
	if not first_try_dates.is_empty():
		label.tooltip_text = "Réussi du premier coup : " + ", ".join(first_try_dates)
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _errors(errors: Array[Dictionary]) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	if errors.is_empty():
		var none := Label.new()
		none.text = "—"
		row.add_child(none)
		return row
	for error: Dictionary in errors:
		row.add_child(_tag("%s ×%d" % [error["answer"], error["count"]], ParentReport.RESISTING))
	return row


func _box(color: Color, radius: int, pad: int, pad_x: int = -1, pad_y: int = -1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad if pad_x < 0 else pad_x
	box.content_margin_right = pad if pad_x < 0 else pad_x
	box.content_margin_top = pad if pad_y < 0 else pad_y
	box.content_margin_bottom = pad if pad_y < 0 else pad_y
	return box


func _margin(x: int, y: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", x)
	margin.add_theme_constant_override("margin_right", x)
	margin.add_theme_constant_override("margin_top", y)
	margin.add_theme_constant_override("margin_bottom", y)
	return margin
