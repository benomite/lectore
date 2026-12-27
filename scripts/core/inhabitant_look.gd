class_name InhabitantLook
extends RefCounted
## La peinture d'un habitant (assets/art/perso/, #264) pour un visage donné : le même habitant, peint
## de la même main, partout où il paraît (carte de l'habitant pendant la livraison, place du village).

const NEUTRAL: StringName = &"neutral"
const HAPPY: StringName = &"happy"
const PUZZLED: StringName = &"puzzled"


## Le chemin du visage `expression` de `character` (data/characters/) : `portrait` pour le neutre,
## `expressions[...]` pour une réaction ; "" s'il n'est pas nommé.
static func face_path(character: Dictionary, expression: StringName) -> String:
	if expression == NEUTRAL:
		return str(character.get("portrait", ""))
	return str((character.get("expressions", {}) as Dictionary).get(String(expression), ""))


## La planche pleine hauteur de `character` (face, profil, dos), ou null tant que l'image n'existe pas.
static func sheet(character: Dictionary) -> Texture2D:
	var path: String = str(character.get("sheet", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## La peinture de ce visage, ou null tant que l'image n'existe pas.
static func face(character: Dictionary, expression: StringName) -> Texture2D:
	var path: String = face_path(character, expression)
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
