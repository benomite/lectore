class_name ExerciseRequest
extends RefCounted
## Ce que SessionDirector demande à un gabarit (docs/02, « Contrat d'un gabarit »).

## Id du gabarit dans ExerciseRegistry (`fix_label`, `find_address`…).
var template_id: String = ""
## Items de contenu : WordItem / RuleItem quand ils existeront ; en attendant,
## tout ce dont ExerciseRequest.item_id_of() sait tirer un id (String,
## Dictionary ou objet avec une propriété `id`).
var items: Array = []
## Niveau d'aide du mot, de 0 (aucune) à 3 (maximum).
var help_level: int = 0
## Intrus imposés (mêmes formes que `items`), pour les gabarits qui en montrent.
var decoys: Array = []
## Contexte de mission (MissionContext plus tard) : habitant, lieu, répliques.
var context: Variant = null
## Graine du tirage, pour rejouer un exercice à l'identique.
var seed: int = 0
## Nombre d'essais avant que la bonne réponse soit montrée (docs/01, « L'erreur »).
var max_attempts: int = RetryFlow.DEFAULT_MAX_ATTEMPTS


func _init(
	p_template_id: String = "",
	p_items: Array = [],
	p_help_level: int = 0,
	p_context: Variant = null,
	p_seed: int = 0
) -> void:
	template_id = p_template_id
	items = p_items
	help_level = clampi(p_help_level, 0, 3)
	context = p_context
	seed = p_seed


## Les ids des items, dans l'ordre de la demande.
func item_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for item: Variant in items:
		ids.append(item_id_of(item))
	return ids


static func item_id_of(item: Variant) -> String:
	if item is String or item is StringName:
		return String(item)
	if item is Dictionary:
		return str(item.get("id", ""))
	if item is Object:
		return str(item.get("id"))
	return str(item)
