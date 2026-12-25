class_name PlaceSets
extends RefCounted
## La table des lieux (#157) : l'id d'un bâtiment du village (`HouseA`…) donne la scène de son décor.
## Un vrai décor remplace un décor provisoire en changeant seulement la ligne de sa maison.

const BY_BUILDING: Dictionary = {
	"HouseA": "res://scenes/places/bakery.tscn",
	"HouseB": "res://scenes/places/riverside.tscn",
	"HouseC": "res://scenes/places/garden.tscn",
}

## Où les décors sont posés dans le monde : loin derrière le village.
const ORIGIN: Vector3 = Vector3(0, 0, -60)


## Le décor du bâtiment, ou null s'il n'en a pas (le bureau de poste, un id inconnu).
static func scene_for(building_id: String) -> PackedScene:
	var path: String = str(BY_BUILDING.get(building_id, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene
