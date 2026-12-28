class_name ControlsLesson
extends RefCounted
## Les trois contrôles que l'enfant essaie une fois chacun avant le premier exercice (invariant n°8) :
## marcher, agir, se faire lire. Un contrôle n'est essayé que lorsque c'est son tour : appuyer sur
## `interact` pendant qu'on apprend à marcher ne compte pas.

const STEPS: Array[StringName] = [&"move", &"interact", &"read_aloud"]
## Ceux des contrôles qui sont un bouton (marcher est le stick).
const BUTTONS: Array[StringName] = [&"interact", &"read_aloud"]
## Distance (au sol, en m) à parcourir pour avoir « marché ».
const WALK_DISTANCE: float = 1.5

var _index: int = 0
var _walk_start: Vector3 = Vector3.INF


## Le contrôle à essayer maintenant, `&""` quand tous sont essayés.
func current() -> StringName:
	return STEPS[_index] if _index < STEPS.size() else &""


func is_done() -> bool:
	return _index >= STEPS.size()


## Le facteur est en `position` : le premier appel fixe le point de départ, puis marcher assez finit « marcher ».
func observe_position(position: Vector3) -> void:
	if current() != &"move":
		return
	if _walk_start == Vector3.INF:
		_walk_start = position
	elif Vector2(position.x - _walk_start.x, position.z - _walk_start.z).length() >= WALK_DISTANCE:
		_index += 1


## Un bouton est pressé : il finit son contrôle s'il est le contrôle du moment.
func press(action: StringName) -> void:
	if BUTTONS.has(action) and action == current():
		_index += 1
