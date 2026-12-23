class_name SyllableEditor
extends HBoxContainer
## Un mot en syllabes colorées, dont la coupure se corrige d'un clic entre deux lettres
## (docs/06 « Écran de vérification »). La logique de coupure est dans WeekEntry.

signal changed(syllables: Array)

const FONT_SIZE: int = 44
const GAP_WIDTH: float = 22.0
const GAP_HEIGHT: float = 72.0

var syllables: Array = []

var _gaps: Dictionary = {}


## Montre un découpage (une copie : l'éditeur ne modifie jamais le tableau reçu).
func setup(value: Array) -> void:
	syllables = value.duplicate()
	_refresh()


## Les lettres du mot, sans coupure.
func letters() -> String:
	return WeekEntry.letters_of(syllables)


## Le bouton entre la lettre `position - 1` et la lettre `position` ; null hors du mot.
func gap(position: int) -> Button:
	return _gaps.get(position) as Button


## Un clic entre deux lettres : pose ou retire la coupure.
func click_gap(position: int) -> void:
	syllables = WeekEntry.toggled(syllables, position)
	_refresh()
	changed.emit(syllables)


func _refresh() -> void:
	_gaps.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()  # le clic vient d'un de ces boutons : jamais `free()` en plein signal
	add_theme_constant_override("separation", 0)
	var text: String = letters()
	var cuts: Array[int] = WeekEntry.cuts_of(syllables)
	var syllable: int = 0
	for index: int in text.length():
		var letter := Label.new()
		letter.text = text[index]
		letter.add_theme_font_size_override("font_size", FONT_SIZE)
		letter.add_theme_color_override("font_color", Palette.SYLLABLE_A if syllable % 2 == 0 else Palette.SYLLABLE_B)
		add_child(letter)
		var position: int = index + 1
		if position < text.length():
			if cuts.has(position):
				syllable += 1
			add_child(_make_gap(position, cuts.has(position)))


func _make_gap(position: int, is_cut: bool) -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(GAP_WIDTH, GAP_HEIGHT)
	button.text = "|" if is_cut else ""
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.add_theme_color_override("font_color", Palette.TEXT)
	button.tooltip_text = "Retirer la coupure" if is_cut else "Couper ici"
	button.pressed.connect(click_gap.bind(position))
	_gaps[position] = button
	return button
