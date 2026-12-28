class_name ExerciseFrame
extends RefCounted
## Pose l'interface d'un exercice dans le cadre d'un lieu (`PlaceSet.exercise_frame`, #259), en tournée
## comme dans les aperçus : le lieu et son habitant restent visibles à côté des étiquettes, qui restent
## blanches et nettes au-dessus du filtre aquarelle (invariant n°3).

## La page de la lettre dictée : l'écran moins la carte de l'habitant, à gauche. Sa lettre et sa machine à
## écrire, en étiquettes de taille normale, ne tiendraient pas dans le cadre d'un lieu.
const LETTER_PAGE: Rect2 = Rect2(0.2, 0.04, 0.78, 0.92)


## Le cadre de l'exercice d'une livraison : la page de la lettre pour la grande livraison, celui du lieu sinon.
static func frame_of(place: PlaceSet, kind: String, exercise: Exercise) -> Rect2:
	return LETTER_PAGE if kind == RoundBuilder.KIND_BIG else exercise.frame_in(place)


## Pose `control` sur `frame` (fractions de l'écran).
static func anchor_to(control: Control, frame: Rect2) -> void:
	control.anchor_left = frame.position.x
	control.anchor_top = frame.position.y
	control.anchor_right = frame.end.x
	control.anchor_bottom = frame.end.y


## Un exercice qui dessine sur son propre calque (`CanvasLayer`) couvrirait tout l'écran : chaque écran
## de ce calque se pose dans le cadre et son fond papier (`Backdrop`) s'efface ; ses étiquettes passent à
## la ligne à la largeur du cadre, pas à celle de l'écran (la consigne de `parcel_count` déborderait).
static func fit_layers(exercise: Exercise, frame: Rect2) -> void:
	for layer: Node in exercise.get_children():
		if not layer is CanvasLayer:
			continue
		for screen: Node in layer.get_children():
			if screen.name == &"Backdrop":
				(screen as CanvasItem).visible = false
			elif screen is Control:
				anchor_to(screen as Control, frame)
				_wrap_labels_to(screen as Control, screen.get_viewport_rect().size.x * frame.size.x)


static func _wrap_labels_to(screen: Control, width: float) -> void:
	for node: Node in screen.find_children("*", "Control", true, false):
		if node is WordLabel:
			var label: WordLabel = node as WordLabel
			label.max_width = width if label.max_width <= 0.0 else minf(label.max_width, width)


## Un exercice mis en page dans `host` (racine `Control`) dont le contenu est plus grand que le cadre (la
## lettre dictée et sa machine à écrire) est réduit d'un même facteur pour y tenir en entier, au lieu de
## déborder sur l'habitant ; il est remis à l'échelle chaque fois que son contenu change de taille.
## Ses étiquettes passent à la ligne à la largeur du cadre : une consigne plus large que le cadre ne
## réduirait pas toute la page.
static func fit_page(exercise: Exercise, host: Control) -> void:
	var root: Node = exercise
	if not root is Control:
		return
	var page: Control = root as Control
	_wrap_labels_to(page, floorf(host.size.x))
	_scale_into(page, host)
	for content: Node in page.get_children():
		if content is Control:
			(content as Control).minimum_size_changed.connect(_scale_into.bind(page, host))


static func _scale_into(page: Control, host: Control) -> void:
	var needed: Vector2 = Vector2.ONE
	for content: Node in page.get_children():
		if content is Control and (content as Control).visible:
			needed = needed.max((content as Control).get_combined_minimum_size())
	var room: Vector2 = host.size
	var fit: float = minf(1.0, minf(room.x / needed.x, room.y / needed.y))
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.scale = Vector2(fit, fit)
	page.size = room / fit
	page.position = Vector2.ZERO
