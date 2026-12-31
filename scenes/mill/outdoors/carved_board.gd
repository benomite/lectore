class_name CarvedBoard
extends MeshInstance3D

const SHADER: Shader = preload("res://shaders/carved_wood.gdshader")
const WEATHERED_WOOD: Color = Color(1.12, 0.92, 0.72)
const POINTS_A_METRE: float = 420.0
const LINE_SPACING: float = 1.12
const HAND_LEANS: float = 0.035
const HAND_RISES: float = 0.035
const FACE_FORWARD: float = 0.002

var words: String
var size: Vector3
var letter_height: float
var pointing: int = SignPlank.NO_POINT


static func saying(text: String, outside: Vector3, letters: float, toward: int = SignPlank.NO_POINT) -> CarvedBoard:
	var board: CarvedBoard = CarvedBoard.new()
	board.name = "Carved_%s" % text.get_slice("\n", 0).to_pascal_case()
	board.words = text
	board.size = outside
	board.letter_height = letters
	board.pointing = toward
	return board


func _ready() -> void:
	var grain: int = hash(words)
	mesh = SignPlank.cut(size, pointing, grain)
	var planks: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, Joinery.WOOD, 1.4)
	planks.set_shader_parameter(&"tint", WEATHERED_WOOD)
	planks.set_shader_parameter(&"painted_on_the_model", true)
	material_override = planks
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "Face"
	face.mesh = SignPlank.front(size, pointing, grain)
	face.position.z = size.z * 0.5 + FACE_FORWARD
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.material_override = _carved_wood(grain)
	add_child(face)
	_chisel_the_letters(face.material_override)
	add_to_group(CrispWords.CARVED)


func corners_on_screen(camera: Camera3D) -> PackedVector2Array:
	return CrispWords.corners_of(self, Vector2(size.x, size.y), camera)


func room_the_words_take() -> Vector2:
	var lines: PackedStringArray = words.split("\n")
	var widest: float = 0.0
	for line: String in lines:
		widest = maxf(widest, WorldText.LETTERS.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, WorldText.FONT_SIZE).x)
	return Vector2(widest / WorldText.FONT_SIZE, lines.size() * LINE_SPACING) * letter_height


func _carved_wood(grain: int) -> ShaderMaterial:
	var wood: ShaderMaterial = ShaderMaterial.new()
	wood.shader = SHADER
	wood.set_shader_parameter(&"painting", Joinery.WOOD)
	wood.set_shader_parameter(&"tint", WEATHERED_WOOD)
	wood.set_shader_parameter(&"groove_color", Palette.TEXT)
	wood.set_shader_parameter(&"board", Vector2(size.x, size.y))
	wood.set_shader_parameter(&"seed", float(grain % 97))
	return wood


func _chisel_the_letters(wood: ShaderMaterial) -> void:
	var bench: SubViewport = SubViewport.new()
	bench.name = "Chisel"
	bench.size = Vector2i(Vector2(size.x, size.y) * POINTS_A_METRE)
	bench.render_target_update_mode = SubViewport.UPDATE_ONCE
	bench.disable_3d = true
	var stencil: Control = Control.new()
	stencil.size = bench.size
	stencil.draw.connect(_draw_by_hand.bind(stencil))
	bench.add_child(stencil)
	add_child(bench)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(bench):
		return
	var carving: Image = bench.get_texture().get_image()
	if carving != null:
		carving.generate_mipmaps()
		wood.set_shader_parameter(&"carving", ImageTexture.create_from_image(carving))
	bench.queue_free()


func _draw_by_hand(stencil: Control) -> void:
	stencil.draw_rect(Rect2(Vector2.ZERO, stencil.size), Color.BLACK)
	var hand: RandomNumberGenerator = RandomNumberGenerator.new()
	hand.seed = hash(words)
	var font: Font = WorldText.LETTERS
	var points: int = roundi(letter_height * POINTS_A_METRE)
	var lines: PackedStringArray = words.split("\n")
	var top: float = (stencil.size.y - lines.size() * points * LINE_SPACING) * 0.5
	for i: int in lines.size():
		var pen: float = (stencil.size.x - font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x) * 0.5
		var base: float = top + points * LINE_SPACING * (i + 0.5) + points * 0.32
		for letter: String in lines[i]:
			var wide: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			var foot: Vector2 = Vector2(pen + wide * 0.5, base + hand.randf_range(-HAND_RISES, HAND_RISES) * points)
			stencil.draw_set_transform(foot, hand.randf_range(-HAND_LEANS, HAND_LEANS))
			stencil.draw_string(font, Vector2(-wide * 0.5, 0.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.WHITE)
			pen += wide
