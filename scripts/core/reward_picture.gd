class_name RewardPicture
extends RefCounted

const PATH: String = "res://assets/art/objets/reward_%s_v1.png"
const SCAN_RESOLUTION: int = 64
const OPAQUE_ALPHA: float = 0.3
const PAPER_WHITE_LEVEL: float = 0.93
const CROP_MARGIN_RATIO: float = 0.03


## La peinture de la récompense `id`, recadrée sur l'objet ; null sans peinture.
static func of(id: String) -> Texture2D:
	var path: String = PATH % id
	if id == "" or not ResourceLoader.exists(path):
		return null
	return cropped_to_object(load(path) as Texture2D)


## Les peintures laissent une grande marge blanche : recadrée, l'objet remplit sa case au lieu d'y paraître petit.
static func cropped_to_object(painting: Texture2D) -> Texture2D:
	var full: Vector2 = painting.get_size()
	var scan: Image = painting.get_image()
	scan.convert(Image.FORMAT_RGBA8)
	scan.resize(SCAN_RESOLUTION, SCAN_RESOLUTION, Image.INTERPOLATE_BILINEAR)
	var first := Vector2i(SCAN_RESOLUTION, SCAN_RESOLUTION)
	var last := Vector2i(-1, -1)
	for y: int in SCAN_RESOLUTION:
		for x: int in SCAN_RESOLUTION:
			var pixel: Color = scan.get_pixel(x, y)
			if pixel.a > OPAQUE_ALPHA and minf(pixel.r, minf(pixel.g, pixel.b)) < PAPER_WHITE_LEVEL:
				first = Vector2i(mini(first.x, x), mini(first.y, y))
				last = Vector2i(maxi(last.x, x), maxi(last.y, y))
	if last.x < 0:
		return painting
	var cell: Vector2 = full / float(SCAN_RESOLUTION)
	var region := Rect2(Vector2(first) * cell, Vector2(last - first + Vector2i.ONE) * cell)
	region = region.grow(full.x * CROP_MARGIN_RATIO).intersection(Rect2(Vector2.ZERO, full))
	var cropped := AtlasTexture.new()
	cropped.atlas = painting
	cropped.region = region
	return cropped
