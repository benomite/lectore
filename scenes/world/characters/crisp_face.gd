class_name CrispFace
extends Node3D

const FACES: StringName = &"crisp_faces"
const HEAD: String = "mixamorig_Head"
const HEAD_SHARE: float = 0.88
const RADIUS_SHARE: float = 0.17

var _height: float


static func of(tall: float, skeleton: Skeleton3D) -> CrispFace:
	var face: CrispFace = CrispFace.new()
	face.name = "CrispFace"
	face._height = tall
	if skeleton == null or skeleton.find_bone(HEAD) < 0:
		face.position.y = tall * HEAD_SHARE
		return face
	var neck: BoneAttachment3D = BoneAttachment3D.new()
	neck.name = "Neck"
	neck.bone_name = HEAD
	skeleton.add_child(neck)
	neck.add_child(face)
	return face


func _ready() -> void:
	add_to_group(FACES)


func circle_on_screen(camera: Camera3D) -> Vector3:
	if camera.is_position_behind(global_position):
		return Vector3.ZERO
	var middle: Vector2 = camera.unproject_position(global_position)
	var edge: Vector2 = camera.unproject_position(global_position + camera.global_basis.x * _height * RADIUS_SHARE)
	return Vector3(middle.x, middle.y, middle.distance_to(edge))
