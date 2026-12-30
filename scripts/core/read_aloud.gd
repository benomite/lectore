extends Node
## Autoload ReadAloud : le bouton de lecture (action `read_aloud`), partout, tout le temps
## (docs/01 « Contrôles », docs/04 « Texte et lecture à voix haute », invariant n°2).
## Cible, dans l'ordre : le WordLabel focalisé, le WordLabel visé (cadre PointedChoices), le WordLabel sous le curseur, puis le WorldText
## visible le plus proche de l'axe de visée. Sans cible, relit la dernière consigne.

const ACTION: StringName = &"read_aloud"

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Dernière consigne donnée (voir `set_instruction`), relue quand rien n'est visé.
var last_instruction: String = ""
## Écart entre le point visé et le centre de l'écran, en pixels.
var aim_from_center: Vector2 = Vector2.ZERO


## Mémorise une consigne, pour que le bouton de lecture la relise quand rien n'est visé.
func set_instruction(text: String) -> void:
	last_instruction = text


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		read_aloud()
		get_viewport().set_input_as_handled()


## Lit la cible, ou la dernière consigne. Renvoie le texte lu ("" si rien à lire).
func read_aloud() -> String:
	var target: Node = pick_target()
	var text: String = str(target.call(&"read_text")) if target != null else last_instruction
	if text.strip_edges().is_empty():
		return ""
	speaker.call(text)
	return text


## Le WordLabel ou le WorldText visé, ou null.
func pick_target() -> Node:
	var labels: Array[WordLabel] = _labels()
	for label: WordLabel in labels:
		if label.has_focus():
			return label
	for label: WordLabel in labels:
		if PointedChoices.is_pointed(label):
			return label
	for label: WordLabel in labels:
		if not label.world_anchored and label.get_global_rect().has_point(label.get_global_mouse_position()):
			return label
	var best: Node = null
	var best_distance: float = INF
	for label: WordLabel in labels:
		if not label.world_anchored:
			continue
		var layer: Control = label.get_parent() as Control
		if layer == null or not Rect2(Vector2.ZERO, layer.size).intersects(label.get_rect()):
			continue  # hors de l'écran : pas visible, pas visé
		var distance: float = label.get_rect().get_center().distance_to(layer.size * 0.5 + aim_from_center)
		if distance < best_distance:
			best = label
			best_distance = distance
	for words: WorldText in _readable_signs():
		var distance: float = words.gap_to_the_aim(aim_from_center)
		if distance < best_distance:
			best = words
			best_distance = distance
	return best


func _readable_signs() -> Array[WorldText]:
	var signs: Array[WorldText] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		var words: WorldText = node as WorldText
		if words != null and words.is_readable():
			signs.append(words)
	return signs


func _labels() -> Array[WordLabel]:
	var labels: Array[WordLabel] = []
	for node: Node in get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP):
		var label: WordLabel = node as WordLabel
		if label != null and label.is_visible_in_tree() and not label.text.strip_edges().is_empty():
			labels.append(label)
	return labels


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
