class_name LetterInHand
extends BoneAttachment3D

const HAND: String = "mixamorig_RightHand"
const ENVELOPE: Vector2 = Vector2(0.3, 0.2)
const THICKNESS: float = 0.012
const STAMP: Vector2 = Vector2(0.05, 0.06)
const BELOW_THE_WRIST: float = 0.17


static func held_by(character: PaintedCharacter) -> LetterInHand:
	var letter: LetterInHand = LetterInHand.new()
	letter.name = "LetterInHand"
	letter.bone_name = HAND
	character.skeleton().add_child(letter)
	letter._fold_the_envelope()
	return letter


func _fold_the_envelope() -> void:
	var envelope: Node3D = Node3D.new()
	envelope.name = "Envelope"
	add_child(envelope)
	envelope.add_child(Joinery.of(Joinery.PLASTER, Color(1.08, 1.05, 0.98)).board(Vector3(ENVELOPE.x, ENVELOPE.y, THICKNESS), Vector3.ZERO).built("Paper"))
	var corner: Vector2 = (ENVELOPE - STAMP) * 0.5 - Vector2.ONE * 0.015
	envelope.add_child(Joinery.of(Joinery.PLASTER, Palette.TERRACOTTA).board(Vector3(STAMP.x, STAMP.y, THICKNESS * 1.3), Vector3(corner.x, corner.y, 0.0)).built("Stamp"))
	envelope.scale = Vector3.ONE / (get_parent() as Skeleton3D).global_basis.get_scale()
	envelope.position = Vector3.UP * BELOW_THE_WRIST * envelope.scale.y
