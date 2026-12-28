extends Control
## Aperçu déterministe de la leçon (l'outil de capture rend cette scène) : la vraie règle « être et avoir au
## présent », une étape de la leçon complète (« nous sommes », avec les lignes d'avant et son exemple) ou le
## rappel des tournées suivantes, sur la page de l'exercice à côté de l'habitant qui la donne. Rien n'est lu à voix haute ici.

const RULE_ID: String = "etre_avoir_present"
const PREVIEW_STEP: int = 3

@export var reminder: bool = false


func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(Palette.PAPER, 0.92)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var characters: Dictionary = ContextPicker.load_characters()
	var teacher: InhabitantCard = (load("res://scenes/ui/inhabitant_card.tscn") as PackedScene).instantiate() as InhabitantCard
	add_child(teacher)
	var ids: Array = characters.keys()
	ids.sort()
	teacher.show_inhabitant(characters[ids[0]])
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	ExerciseFrame.anchor_to(host, ExerciseFrame.LETTER_PAGE)
	add_child(host)
	var card := LessonCard.new()
	card.speaker = func(_text: String) -> void: pass
	host.add_child(card)
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	var steps: Array[Dictionary] = RuleLesson.steps(RuleCatalog.load_rule(RULE_ID), RuleLesson.REMINDER if reminder else RuleLesson.FULL)
	card.open(steps, str(lines["lesson_next"]).replace("{interact}", InputHints.glyph_for(InputHints.KEYBOARD, &"interact")))
	var advances: int = 0 if reminder else mini(PREVIEW_STEP, steps.size() - 1)
	for _advance: int in advances:
		card.advance()
