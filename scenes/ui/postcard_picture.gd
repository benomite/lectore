class_name PostcardPicture
extends RefCounted


## La peinture d'une carte de `data/postcards.json` ; null quand la carte n'en a pas ou qu'elle n'est pas encore peinte.
static func texture_of(card: Dictionary) -> Texture2D:
	var path: String = str(card.get("picture", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func view(card: Dictionary, size: Vector2) -> TextureRect:
	var texture: Texture2D = texture_of(card)
	if texture == null:
		return null
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
