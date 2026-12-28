class_name SessionPlan
extends RefCounted
## Plan d'une tournée, produit par SessionPlanner (docs/02 « Composer une tournée »).
## Sérialisable ; la même graine et les mêmes entrées redonnent le même plan.

var seed: int = 0
var role: String = ""
var date: String = ""
## Livraisons : { "template": String, "items": Array[String], "help_level": int }.
var deliveries: Array[Dictionary] = []
## Rôle « succeed » (3e tournée) : la grosse livraison, avec les mots de la semaine comme éléments.
## Tant que sa scène n'existe pas, le plan garde aussi tri + livraisons normales (jouables).
var big_delivery: bool = false
var big_items: Array[String] = []
## Les contextes de mission (habitants) des livraisons, dans l'ordre : ContextPicker les choisit
## une fois la tournée composée ; l'historique s'en sert pour ne pas les répéter.
var contexts: Array[String] = []


## Les gabarits de la tournée, dans l'ordre de jeu (les livraisons).
func templates() -> PackedStringArray:
	var out := PackedStringArray()
	for delivery: Dictionary in deliveries:
		out.append(delivery["template"])
	return out


func to_dict() -> Dictionary:
	return {
		"seed": seed,
		"role": role,
		"date": date,
		"deliveries": deliveries.duplicate(true),
		"big_delivery": big_delivery,
		"big_items": big_items.duplicate(),
		"contexts": contexts.duplicate(),
	}
