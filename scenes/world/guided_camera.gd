class_name GuidedCamera
extends Camera3D
## Caméra guidée (docs/01, docs/04) : elle prend le plan de la dernière `CameraZone` où le facteur
## est entré et glisse vers lui en douceur. Trois garanties, dans cet ordre :
## 1. le plan change sans à-coup (glissement amorti, borné en vitesse et en rotation) ;
## 2. rien ne disparaît du décor : quand une maison, un arbre ou une colline cacherait le facteur, la caméra
##    change de place (plus près, plus bas sous un arbre, ou plus haut) et revient quand la voie est libre ;
##    levée, elle resserre son champ et le facteur garde sa taille à l'écran ;
## 3. le facteur reste dans le cadre sûr de l'écran : si le plan glissant l'en laisse sortir, la caméra
##    se décale du strict nécessaire.
## Aucune entrée joueur n'est lue ici : l'enfant ne gère que son personnage.

@export var target: Node3D
## Vitesse de glissement vers le plan (1/s) : plus haut, plus sec.
@export var smoothing: float = 3.0
## Vitesse maximale de la caméra (m/s) et de sa rotation (rad/s) pendant un changement de plan.
@export var max_speed: float = 14.0
@export var max_turn: float = 1.5
## Marge du cadre sûr, en part de l'écran depuis chaque bord : 0,18 laisse le facteur dans le
## rectangle central qui couvre 64 % de la largeur et de la hauteur.
@export_range(0.0, 0.45) var safe_margin: float = 0.18
## Hauteurs (au-dessus des pieds) des points du facteur qui doivent rester dans le cadre sûr.
@export var feet_height: float = 0.1
@export var head_height: float = 1.6
## Couches physiques des bâtiments et des arbres qui peuvent cacher le facteur.
@export_flags_3d_physics var occluder_mask: int = Solids.WALLS | Solids.FOLIAGE
## Vitesse à laquelle la caméra monte ou descend (m/s) s'approche ou recule (part de sa distance par
## seconde) et tourne autour du facteur (rad/s).
@export var lift_speed: float = 5.0
@export var approach_speed: float = 0.6
@export var side_speed: float = 0.7

## Les places de la caméra, de la préférée à la dernière : part de sa distance (x), hauteur ajoutée (y, en m)
## et pas de côté autour du facteur (z, en rad).
const EVERYTHING_THAT_STANDS: int = Solids.WALLS | Solids.FURNITURE | Solids.PASSERS_BY | Solids.FOLIAGE
const STANCES: Array[Vector3] = [
	Vector3(1.0, 0.0, 0.0), Vector3(0.8, 0.0, 0.0), Vector3(0.62, 0.0, 0.0), Vector3(1.0, 1.5, 0.0),
	Vector3(0.9, 0.0, 0.35), Vector3(0.9, 0.0, -0.35), Vector3(0.62, -2.0, 0.0), Vector3(1.0, 3.0, 0.0),
	Vector3(0.75, 0.0, 0.6), Vector3(0.75, 0.0, -0.6), Vector3(0.6, -2.0, 0.6), Vector3(0.6, -2.0, -0.6),
	Vector3(0.45, 0.8, 0.0), Vector3(0.45, 2.2, 0.0), Vector3(0.45, 1.5, 0.7), Vector3(0.45, 1.5, -0.7),
	Vector3(0.45, 3.6, 0.0), Vector3(1.0, 4.5, 0.0), Vector3(0.9, 3.0, 0.5), Vector3(0.9, 3.0, -0.5), Vector3(1.0, 6.0, 0.0), Vector3(0.6, -1.0, 0.95), Vector3(0.6, -1.0, -0.95),
	Vector3(0.45, 5.5, 0.0), Vector3(1.0, 8.0, 0.0), Vector3(0.45, 8.0, 0.0),
	Vector3(0.7, 3.5, 1.5), Vector3(0.7, 3.5, -1.5), Vector3(0.8, 12.0, 0.0), Vector3(0.7, 4.0, PI), Vector3(0.3, 16.0, 0.0),
]
const SECONDS_BEFORE_COMING_BACK: float = 0.8
const ROOM_AROUND_THE_EYE: float = 0.7
const SHOULDER: float = 0.45
const ABOVE_THE_GROUND: float = 0.7
const GROUND_LOOKS: int = 8
const WIDEST: float = 1.3

## Délai maximal (s) et écart toléré (m) pour rejoindre le plan après un décor, le facteur continuant de marcher.
const REJOIN_TIME: float = 5.0
const REJOIN_TOLERANCE: float = 0.05
## Écart (m) toléré entre le plan amorti et le plan de la zone pour que le retour soit fini.
const REJOIN_SETTLED: float = 0.5
## Écart de visée (rad) toléré pour la même raison : une caméra revenue à sa place mais encore mal tournée cadre le vide.
const REJOIN_TURNED: float = 0.05
## Zones qui contiennent le facteur, la plus récente en dernier.
var _zones: Array[CameraZone] = []
var _framed: bool = false
## Position et visée glissantes, avant correction (cadre sûr) : l'état amorti de la caméra.
var _eased: Transform3D
var _eased_fov: float = 40.0
var _lift: float = 0.0
var _closeness: float = 1.0
var _aside: float = 0.0
var _stance: int = 0
var _better_for: float = 0.0
var _in_set: bool = false
var _looking_closely: bool = false
var _close_view: Transform3D
var _close_fov: float
## Vrai juste après la sortie d'un décor : la caméra rejoint son plan à vitesse bornée, cadre sûr compris.
var _rejoining: bool = false
## Temps (s) qu'il reste à la caméra pour rejoindre son plan : passé ce délai, le cadre sûr reprend la main.
var _rejoin_left: float = 0.0


func enter_set(shot: Transform3D, shot_fov: float) -> void:
	_in_set = true
	_looking_closely = false
	global_transform = shot
	fov = shot_fov


## La caméra revient au plan de la zone où se tient le facteur : elle y glisse depuis le décor.
func leave_set() -> void:
	if _in_set:
		_rejoin_from_here()
	_in_set = false


func look_closely(view: Transform3D, view_fov: float) -> void:
	_looking_closely = true
	_close_view = view
	_close_fov = view_fov


func look_away() -> void:
	if _looking_closely:
		_rejoin_from_here()
	_looking_closely = false


func is_looking_closely() -> bool:
	return _looking_closely


func _rejoin_from_here() -> void:
	# L'état amorti repart de là où la caméra se trouve dans le décor, sinon elle sauterait vers l'ancien plan.
	_eased = global_transform
	_eased_fov = fov
	_lift = 0.0
	_closeness = 1.0
	_aside = 0.0
	_stance = 0
	_rejoining = true
	_rejoin_left = REJOIN_TIME


func in_set() -> bool:
	return _in_set


## Vrai tant que la caméra rejoint son plan après un décor : le cadre sûr n'est garanti qu'une fois arrivée.
func rejoining() -> bool:
	return _rejoining


func _ready() -> void:
	for node: Node in get_tree().get_nodes_in_group(CameraZone.GROUP):
		var zone: CameraZone = node as CameraZone
		zone.target_entered.connect(_on_target_entered)
		zone.target_exited.connect(_on_target_exited)


## Zone dont la caméra suit le plan, ou null avant la première entrée.
func zone() -> CameraZone:
	return _zones.back() if not _zones.is_empty() else null


## Hauteur dont la caméra est levée pour dégager le facteur d'un bâtiment.
func lift() -> float:
	return _lift


func _on_target_entered(entered: CameraZone, body: Node3D) -> void:
	if body != target:
		return
	_zones.erase(entered)
	_zones.append(entered)


func _on_target_exited(exited: CameraZone, body: Node3D) -> void:
	if body == target:
		_zones.erase(exited)


func _physics_process(delta: float) -> void:
	if _in_set:
		return
	if _looking_closely:
		var share: float = 1.0 - exp(-smoothing * delta)
		global_transform = _glide(global_transform, _close_view, share, delta, max_speed)
		fov = lerpf(fov, _close_fov, share)
		return
	var current: CameraZone = zone()
	if current == null or target == null:
		return
	var focus: Vector3 = current.focus_target(target.global_position)
	var shot: Transform3D = current.framing(target.global_position)
	if not _framed:
		# Premier plan : on s'y pose sans glisser depuis l'origine.
		_eased = shot
		_eased_fov = current.fov
		_framed = true
	else:
		var weight: float = 1.0 - exp(-smoothing * delta)
		_eased = _glide(_eased, shot, weight, delta, max_speed)
		_eased_fov = lerpf(_eased_fov, current.fov, weight)
	var looked_at: Vector3 = _eased.origin - _eased.basis.z * shot.origin.distance_to(focus)
	_change_place(looked_at, delta)
	var lifted: Transform3D = _placed(looked_at, Vector3(_closeness, _lift, _aside))
	fov = _lifted_fov(_eased, lifted, _eased_fov)
	var wanted: Vector3 = lifted.origin + _safe_shift(lifted)
	if _rejoining:
		# Le cadre sûr ne s'applique pas d'un coup : depuis le décor, il téléporterait la caméra.
		var reached: Vector3 = global_position.move_toward(wanted, max_speed * delta)
		_rejoin_left -= delta
		# Le plan amorti doit lui aussi avoir rejoint le plan de la zone : sinon la caméra, « arrivée » sur un plan
		# encore au milieu du village, repartirait d'un coup vers le facteur dès la fin du délai (#225).
		var settled: bool = _eased.origin.distance_to(shot.origin) < REJOIN_SETTLED \
				and _eased.basis.get_rotation_quaternion().angle_to(shot.basis.get_rotation_quaternion()) < REJOIN_TURNED
		_rejoining = (reached.distance_to(wanted) > REJOIN_TOLERANCE or not settled) and _rejoin_left > 0.0
		wanted = reached
	global_transform = Transform3D(lifted.basis, wanted)


## Un pas de `from` vers `to` : amorti, mais borné en déplacement et en rotation.
func _glide(from: Transform3D, to: Transform3D, weight: float, delta: float, speed: float) -> Transform3D:
	var step: Vector3 = ((to.origin - from.origin) * weight).limit_length(speed * delta)
	var turn: Basis = from.basis.slerp(to.basis, weight)
	var angle: float = from.basis.get_rotation_quaternion().angle_to(turn.get_rotation_quaternion())
	if angle > max_turn * delta:
		turn = from.basis.slerp(turn, max_turn * delta / angle)
	return Transform3D(turn, from.origin + step)


## Le plan amorti vu depuis une place `stance` (voir `STANCES`), toujours braqué sur `looked_at`.
func _placed(looked_at: Vector3, stance: Vector3) -> Transform3D:
	var eye: Vector3 = looked_at + (_eased.origin - looked_at).rotated(Vector3.UP, stance.z) * stance.x + Vector3.UP * stance.y
	return Transform3D(Basis.looking_at(looked_at - eye, Vector3.UP), eye)


func _postman_head() -> Vector3:
	return target.global_position + Vector3.UP * head_height


func _postman_chest() -> Vector3:
	return target.global_position + Vector3.UP * (feet_height + head_height) * 0.5


func _lifted_fov(base: Transform3D, lifted: Transform3D, base_fov: float) -> float:
	var postman_chest: Vector3 = _postman_chest()
	var closeness: float = base.origin.distance_to(postman_chest) / lifted.origin.distance_to(postman_chest)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) * minf(closeness, WIDEST)))


func _change_place(looked_at: Vector3, delta: float) -> void:
	var best: int = _first_clear_stance(looked_at)
	_better_for = _better_for + delta if best < _stance else 0.0
	if best > _stance or _better_for > SECONDS_BEFORE_COMING_BACK:
		_stance = best
		_better_for = 0.0
	_closeness = _drift(_closeness, STANCES[_stance].x, approach_speed, delta)
	_lift = _drift(_lift, STANCES[_stance].y, lift_speed, delta)
	_aside = _drift(_aside, STANCES[_stance].z, side_speed, delta)


func _drift(from: float, to: float, speed: float, delta: float) -> float:
	return move_toward(from, lerpf(from, to, 1.0 - exp(-smoothing * delta)), speed * delta)


func _first_clear_stance(looked_at: Vector3) -> int:
	for is_good_enough: Callable in [_sees_the_postman_from, _sees_his_head_from, _is_in_the_open]:
		for i: int in STANCES.size():
			if is_good_enough.call(_placed(looked_at, STANCES[i])):
				return i
	return STANCES.size() - 1


func _is_in_the_open(view: Transform3D) -> bool:
	return _has_room_at(view.origin) and _is_above_the_ground(view.origin, _postman_head())


func _sees_his_head_from(view: Transform3D) -> bool:
	return _is_in_the_open(view) and _is_clear(view.origin, _postman_head())


func _sees_the_postman_from(view: Transform3D) -> bool:
	var shoulders: Vector3 = _postman_chest()
	return _sees_his_head_from(view) \
			and _is_clear(view.origin, shoulders + view.basis.x * SHOULDER) and _is_clear(view.origin, shoulders - view.basis.x * SHOULDER)


func could_look_closely_from(eye: Vector3, seen: Vector3) -> bool:
	return _has_room_at(eye, EVERYTHING_THAT_STANDS) and _is_clear(eye, seen, EVERYTHING_THAT_STANDS)


func _has_room_at(eye: Vector3, among: int = occluder_mask) -> bool:
	var bubble: SphereShape3D = SphereShape3D.new()
	bubble.radius = ROOM_AROUND_THE_EYE
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = bubble
	query.transform.origin = eye
	query.collision_mask = among
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _is_above_the_ground(eye: Vector3, head: Vector3) -> bool:
	for look: int in GROUND_LOOKS:
		var point: Vector3 = eye.lerp(head, float(look) / GROUND_LOOKS)
		if point.y < VillageRelief.height_at(Vector2(point.x, point.z)) + ABOVE_THE_GROUND:
			return false
	return true


func _is_clear(eye: Vector3, seen: Vector3, among: int = occluder_mask) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, seen, among)
	var body: CollisionObject3D = target as CollisionObject3D
	if body != null:
		query.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Décalage de la caméra (repère monde, dans son plan image) qui remet le facteur dans le cadre sûr ;
## nul quand il y est déjà.
func _safe_shift(view: Transform3D) -> Vector3:
	var size: Vector2 = get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector3.ZERO
	var half_tan: float = tan(deg_to_rad(fov) * 0.5)
	var limit: float = 1.0 - 2.0 * safe_margin
	var low: Vector2 = Vector2(-INF, -INF)
	var high: Vector2 = Vector2(INF, INF)
	var inverse: Transform3D = view.affine_inverse()
	for height: float in [feet_height, head_height]:
		var local: Vector3 = inverse * (target.global_position + Vector3.UP * height)
		var depth: float = -local.z
		if depth < 0.1:
			continue
		var half: Vector2 = Vector2(depth * half_tan * size.x / size.y, depth * half_tan) * limit
		low = Vector2(maxf(low.x, local.x - half.x), maxf(low.y, local.y - half.y))
		high = Vector2(minf(high.x, local.x + half.x), minf(high.y, local.y + half.y))
	var shift: Vector2 = Vector2(_into(low.x, high.x), _into(low.y, high.y))
	return view.basis * Vector3(shift.x, shift.y, 0.0)


## 0 ramené dans [low, high] ; le milieu si le facteur est trop grand pour tenir dans l'intervalle.
static func _into(low: float, high: float) -> float:
	if is_inf(low) or is_inf(high):
		return 0.0
	if low > high:
		return (low + high) * 0.5
	return clampf(0.0, low, high)
