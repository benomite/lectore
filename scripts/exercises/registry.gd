class_name ExerciseRegistry
extends RefCounted
## Registre des gabarits, trouvés par id (docs/04 « Exercices »).
## Chaque gabarit y déclare sa scène et les étapes du mot qu'il couvre (docs/02).

## Les gabarits du jeu. Chaque gabarit ajoute ici sa ligne :
## "<id>": { "path": "res://scenes/exercises/<id>/<id>.tscn", "stages": [...] }
const TEMPLATES: Dictionary = {
	"find_address": {"path": "res://scenes/exercises/find_address/find_address.tscn", "stages": ["hear", "recognize"]},
	"fix_label": {"path": "res://scenes/exercises/fix_label/fix_label.tscn", "stages": ["recognize", "rebuild"]},
	"odd_one_out": {"path": "res://scenes/exercises/odd_one_out/odd_one_out.tscn", "stages": ["recognize"]},
	"tricky_part": {"path": "res://scenes/exercises/tricky_part/tricky_part.tscn", "stages": ["rebuild"]},
	"letter_stamps": {"path": "res://scenes/exercises/letter_stamps/letter_stamps.tscn", "stages": ["rebuild", "write"]},
	"sort_mail": {"path": "res://scenes/exercises/sort_mail/sort_mail.tscn", "stages": ["hear"]},
	"parcel_count": {"path": "res://scenes/exercises/parcel_count/parcel_count.tscn", "stages": ["rule"]},
	"living_sentence": {"path": "res://scenes/exercises/living_sentence/living_sentence.tscn", "stages": ["rule"]},
	"riddle": {"path": "res://scenes/exercises/riddle/riddle.tscn", "stages": ["rule"]},
	"wet_letter": {"path": "res://scenes/exercises/wet_letter/wet_letter.tscn", "stages": ["rule"]},
	"missing_word": {"path": "res://scenes/exercises/missing_word/missing_word.tscn", "stages": ["rule"]},
	"typewriter": {"path": "res://scenes/exercises/typewriter/typewriter.tscn", "stages": ["write"]},
	"syllable_typewriter": {"path": "res://scenes/exercises/syllable_typewriter/syllable_typewriter.tscn", "stages": ["rebuild", "write"]},
}

## Étapes du mot (docs/02 « Progression par mot ») et cibles hors mot.
const STAGES: PackedStringArray = ["hear", "recognize", "rebuild", "write", "mastered", "rule", "reading"]

var _entries: Dictionary = {}  # id -> { "path": String, "stages": PackedStringArray }


## Le registre du jeu, rempli depuis TEMPLATES.
static func create_default() -> ExerciseRegistry:
	var registry := ExerciseRegistry.new()
	for id: String in TEMPLATES:
		var entry: Dictionary = TEMPLATES[id]
		registry.register(id, entry["path"], PackedStringArray(entry["stages"]))
	return registry


## Enregistre un gabarit. `path` mène à une scène (.tscn) dont la racine étend
## Exercise, ou à un script qui étend Exercise. Rend false si l'entrée est invalide.
func register(id: String, path: String, stages: PackedStringArray) -> bool:
	if id.is_empty():
		push_error("ExerciseRegistry: id vide")
		return false
	if _entries.has(id):
		push_error("ExerciseRegistry: gabarit « %s » déjà enregistré" % id)
		return false
	for stage: String in stages:
		if not STAGES.has(stage):
			push_error("ExerciseRegistry: étape inconnue « %s » pour « %s »" % [stage, id])
			return false
	_entries[id] = {"path": path, "stages": stages}
	return true


func has(id: String) -> bool:
	return _entries.has(id)


func ids() -> PackedStringArray:
	var out := PackedStringArray(_entries.keys())
	out.sort()
	return out


func path_of(id: String) -> String:
	return _entries[id]["path"] if _entries.has(id) else ""


func stages_of(id: String) -> PackedStringArray:
	return _entries[id]["stages"] if _entries.has(id) else PackedStringArray()


## Les gabarits qui couvrent une étape du mot, triés par id.
func ids_for_stage(stage: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ids():
		if stages_of(id).has(stage):
			out.append(id)
	return out


## Crée le gabarit `id`, prêt à recevoir start(request). Null si inconnu ou invalide.
func instantiate(id: String) -> Exercise:
	if not _entries.has(id):
		push_error("ExerciseRegistry: gabarit inconnu « %s »" % id)
		return null
	var resource: Resource = load(path_of(id))
	var node: Object = null
	if resource is PackedScene:
		node = (resource as PackedScene).instantiate()
	elif resource is Script:
		node = (resource as Script).new()
	if node is Exercise:
		return node
	push_error("ExerciseRegistry: « %s » ne mène pas à un Exercise" % path_of(id))
	if node is Node:
		(node as Node).free()
	return null
