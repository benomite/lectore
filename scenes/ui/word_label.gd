class_name WordLabel
extends PanelContainer
## Mot net sur étiquette blanche (docs/03). Aucun matériau, aucun shader : il se dessine
## au-dessus du rendu aquarelle, jamais dedans (invariant n°3).
## Cible du bouton de lecture (autoload ReadAloud) ; syllabes colorées activables (docs/03).

## Groupe des cibles de `read_aloud`.
const TARGET_GROUP: StringName = &"read_aloud_targets"
## Écart gardé entre une étiquette et chaque bord de l'écran.
const SCREEN_MARGIN: float = 48.0
const RESERVE_MARGIN: float = 8.0

@export var text: String = "":
	set(value):
		text = value
		_refresh()

## Découpage syllabique du mot (docs/05 `syllables`). Vide : découpage automatique (Syllabifier).
@export var syllables: PackedStringArray = PackedStringArray():
	set(value):
		syllables = value
		_refresh()

## Aide « syllabes colorées » : alternance vert / rouille (Palette.SYLLABLE_A / SYLLABLE_B).
@export var colored_syllables: bool = false:
	set(value):
		colored_syllables = value
		_refresh()

## Ce que le bouton de lecture dit, s'il doit en dire plus que l'étiquette n'en montre
## (une consigne qui fait entendre le mot à recomposer sans l'écrire). Vide : `text`.
@export var spoken_text: String = ""

## Forme du papier : étiquette, étiquette de colis, lettre, enseigne ou bulle d'habitant.
@export var shape: PaperLabel.Shape = PaperLabel.Shape.LABEL:
	set(value):
		shape = value
		_paint_paper()

@export var wash: Color = Palette.OCHRE:
	set(value):
		wash = value
		_paint_paper()

## Largeur au-delà de laquelle le texte passe à la ligne, étiquette comprise. 0 : la largeur de
## l'écran moins ses marges. Un texte plus étroit garde sa largeur, sur une ligne.
@export var max_width: float = 0.0:
	set(value):
		max_width = value
		_refresh()

## Nombre de lignes dont la place est gardée même quand le texte est plus court ou vide : une
## étiquette qui se remplit ne pousse alors rien. 0 : la hauteur du texte.
@export var reserved_lines: int = 0:
	set(value):
		reserved_lines = value
		_refresh()

## Vrai pour l'étiquette d'un lieu de la carte : visée par la direction du regard, pas par le curseur.
var world_anchored: bool = false

@onready var _label: Label = $Text
@onready var _syllable_row: HBoxContainer = $Syllables


func _ready() -> void:
	add_to_group(TARGET_GROUP)
	_paint_paper()
	_label.add_theme_color_override("font_color", Palette.TEXT)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	get_viewport().size_changed.connect(_fit_text_width)
	_refresh()


## Montre `shown` : l'étiquette garde sa place, seule son encre change.
func reveal(shown: String) -> void:
	text = shown
	modulate.a = 1.0
	add_to_group(TARGET_GROUP)


## Efface le texte sans retirer l'étiquette de la page : rien autour ne bouge, rien n'est à lire.
func conceal() -> void:
	text = ""
	spoken_text = ""
	modulate.a = 0.0
	remove_from_group(TARGET_GROUP)


func is_concealed() -> bool:
	return modulate.a == 0.0


## Le texte lu par le bouton de lecture.
func read_text() -> String:
	return spoken_text if not spoken_text.strip_edges().is_empty() else text


## La largeur que l'étiquette ne dépasse jamais : `max_width`, et jamais plus que l'écran.
func width_limit() -> float:
	var screen: float = get_viewport_rect().size.x - 2.0 * SCREEN_MARGIN
	return minf(max_width, screen) if max_width > 0.0 else screen


## Écrit le texte dans une autre taille ; la largeur se règle à nouveau sur l'écran.
func set_font_size(font_size: int) -> void:
	($Text as Label).add_theme_font_size_override(&"font_size", font_size)
	_refresh()


func font_size() -> int:
	return ($Text as Label).get_theme_font_size(&"font_size")


## La hauteur de l'étiquette, cadre compris, si son texte était écrit dans cette taille, une ligne
## par ligne du texte.
func height_at(font_size: int) -> float:
	return height_of_lines(font_size, text.split("\n").size())


func height_of_lines(font_size: int, lines: int) -> float:
	var label: Label = $Text
	var line: float = label.get_theme_font(&"font").get_height(font_size) + label.get_theme_constant(&"line_spacing")
	return get_theme_stylebox(&"panel").get_minimum_size().y + line * lines


## Les syllabes affichées, mot par mot (une liste par mot du texte).
func syllables_by_word() -> Array[PackedStringArray]:
	var words: PackedStringArray = text.split(" ", false)
	var result: Array[PackedStringArray] = []
	if words.size() == 1 and not syllables.is_empty() and "".join(syllables) == words[0]:
		result.append(syllables)
		return result
	for word: String in words:
		result.append(Syllabifier.split(word))
	return result


func _paint_paper() -> void:
	if is_node_ready():
		add_theme_stylebox_override(&"panel", PaperLabel.sheet(shape, wash))
		_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_label.text = text
	_fit_text_width()
	if reserved_lines > 0:
		custom_minimum_size.y = height_of_lines(_label.get_theme_font_size(&"font_size"), reserved_lines)
	_label.visible = not colored_syllables
	_syllable_row.visible = colored_syllables
	for child: Node in _syllable_row.get_children():
		_syllable_row.remove_child(child)
		child.free()
	if not colored_syllables:
		return
	var font_size: int = _label.get_theme_font_size("font_size")
	var words: Array[PackedStringArray] = syllables_by_word()
	for w: int in words.size():
		if w > 0:
			_syllable_row.add_child(_piece(" ", Palette.TEXT, font_size))
		# Chaque mot repart du vert : la première syllabe se repère toujours de la même façon.
		for s: int in words[w].size():
			var color: Color = Palette.SYLLABLE_A if s % 2 == 0 else Palette.SYLLABLE_B
			_syllable_row.add_child(_piece(words[w][s], color, font_size))


## La largeur de l'étiquette, cadre compris, si elle portait `candidate` : de quoi réserver la place
## du plus large des textes qu'elle montrera. `RESERVE_MARGIN` absorbe l'écart d'arrondi entre un
## texte d'un bloc et le même texte en syllabes colorées.
func width_for(candidate: String) -> float:
	var frame: float = get_theme_stylebox(&"panel").get_minimum_size().x
	return minf(_one_line_width(candidate) + RESERVE_MARGIN, _text_width_limit(candidate, frame)) + frame


func _fit_text_width() -> void:
	var frame: float = get_theme_stylebox(&"panel").get_minimum_size().x
	_label.custom_minimum_size.x = minf(_one_line_width(text), _text_width_limit(text, frame))


func _text_width_limit(candidate: String, frame: float) -> float:
	return maxf(width_limit() - frame, widest_word_width(candidate))


func _one_line_width(candidate: String) -> float:
	var font_size: int = _label.get_theme_font_size(&"font_size")
	return ceilf(_label.get_theme_font(&"font").get_multiline_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


## La largeur du mot le plus long du texte : en dessous, le retour à la ligne couperait un mot.
func widest_word_width(candidate: String = text) -> float:
	var font: Font = _label.get_theme_font(&"font")
	var font_size: int = _label.get_theme_font_size(&"font_size")
	var widest: float = 0.0
	for word: String in candidate.split(" ", false):
		widest = maxf(widest, ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x))
	return widest


func _piece(piece: String, color: Color, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = piece
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label
