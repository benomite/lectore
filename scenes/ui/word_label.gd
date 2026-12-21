class_name WordLabel
extends PanelContainer
## Mot net sur étiquette blanche (docs/03). Aucun matériau, aucun shader : il se dessine
## au-dessus du rendu aquarelle, jamais dedans (invariant n°3).
## Cible du bouton de lecture (autoload ReadAloud) ; syllabes colorées activables (docs/03).

## Groupe des cibles de `read_aloud`.
const TARGET_GROUP: StringName = &"read_aloud_targets"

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

## Vrai pour l'étiquette d'un WorldText : visée par la direction du regard, pas par le curseur.
var world_anchored: bool = false

@onready var _label: Label = $Text
@onready var _syllable_row: HBoxContainer = $Syllables


func _ready() -> void:
	add_to_group(TARGET_GROUP)
	_label.add_theme_color_override("font_color", Palette.TEXT)
	_refresh()


## Le texte lu par le bouton de lecture.
func read_text() -> String:
	return spoken_text if not spoken_text.strip_edges().is_empty() else text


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


func _refresh() -> void:
	if not is_node_ready():
		return
	_label.text = text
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


func _piece(piece: String, color: Color, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = piece
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label
