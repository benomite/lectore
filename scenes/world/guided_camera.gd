class_name GuidedCamera
extends Camera3D
## Caméra guidée (docs/01, docs/04) : elle prend le plan de la dernière `CameraZone` où le facteur
## est entré et glisse vers lui en douceur. Trois garanties, dans cet ordre :
## 1. le plan change sans à-coup (glissement amorti, borné en vitesse et en rotation) ;
## 2. un bâtiment qui cacherait le facteur fait monter la caméra, qui redescend quand la voie est libre ;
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
## Couches physiques des bâtiments qui peuvent cacher le facteur.
@export_flags_3d_physics var occluder_mask: int = 1
## Hauteur maximale de la caméra levée pour voir par-dessus un bâtiment (m), et sa vitesse (m/s).
@export var max_lift: float = 6.0
@export var lift_speed: float = 5.0

## Vitesse de glissement vers (ou depuis) le décor d'une livraison : une seconde environ, sans écran noir.
@export var set_smoothing: float = 4.0
## Délai maximal (s) et écart toléré (m) pour rejoindre le plan après un décor, le facteur continuant de marcher.
const REJOIN_TIME: float = 5.0
const REJOIN_TOLERANCE: float = 0.05
## Écart (m) toléré entre le plan amorti et le plan de la zone pour que le retour soit fini.
const REJOIN_SETTLED: float = 0.5
## Écart de visée (rad) toléré pour la même raison : une caméra revenue à sa place mais encore mal tournée cadre le vide.
const REJOIN_TURNED: float = 0.05
## Au-delà de cet écart (m) entre le décor et le plan, le décor est derrière l'horizon (#286) : la caméra le quitte
## en une seconde environ (vitesse proportionnelle à l'écart) au lieu de traverser le vide à `max_speed`.
const FAR_SET_DISTANCE: float = 40.0

## Zones qui contiennent le facteur, la plus récente en dernier.
var _zones: Array[CameraZone] = []
var _framed: bool = false
## Position et visée glissantes, avant correction (cadre sûr) : l'état amorti de la caméra.
var _eased: Transform3D
var _eased_fov: float = 40.0
var _lift: float = 0.0
var _in_set: bool = false
## Vrai juste après la sortie d'un décor : la caméra rejoint son plan à vitesse bornée, cadre sûr compris.
var _rejoining: bool = false
## Temps (s) qu'il reste à la caméra pour rejoindre son plan : passé ce délai, le cadre sûr reprend la main.
var _rejoin_left: float = 0.0
## Vrai quand la caméra revient d'un décor lointain : elle garde sa vitesse proportionnelle jusqu'à son plan.
var _rejoining_far: bool = false
var _set_shot: Transform3D = Transform3D.IDENTITY
var _set_fov: float = 40.0


## La caméra glisse vers le plan d'un décor de livraison (#157) et y reste jusqu'à `leave_set`.
func enter_set(shot: Transform3D, shot_fov: float) -> void:
	_in_set = true
	_set_shot = shot
	_set_fov = shot_fov


## La caméra revient au plan de la zone où se tient le facteur : elle y glisse depuis le décor.
func leave_set() -> void:
	if _in_set and _is_far_from_zone_plan():
		_cut_to_zone_plan()
	elif _in_set:
		# L'état amorti repart de là où la caméra se trouve dans le décor, sinon elle sauterait vers l'ancien plan.
		_eased = global_transform
		_eased_fov = fov
		_lift = 0.0
		_rejoining = true
		_rejoining_far = false
		_rejoin_left = REJOIN_TIME
	_in_set = false


## Vrai quand le décor quitté est derrière l'horizon du plan de la zone : le glisser montrerait ciel et collines (#299).
func _is_far_from_zone_plan() -> bool:
	var current: CameraZone = zone()
	if current == null or target == null:
		return false
	return global_position.distance_to(current.framing(target.global_position).origin) > FAR_SET_DISTANCE


## Coupe directement au plan de la zone : la première image de la marche montre le village et le facteur.
func _cut_to_zone_plan() -> void:
	var current: CameraZone = zone()
	global_transform = current.framing(target.global_position)
	fov = current.fov
	_framed = false
	_lift = 0.0
	_rejoining = false
	_rejoining_far = false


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
		var pull: float = 1.0 - exp(-set_smoothing * delta)
		global_transform = global_transform.interpolate_with(_set_shot, pull)
		fov = lerpf(fov, _set_fov, pull)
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
		_eased = _glide(_eased, shot, weight, delta, _glide_speed(_eased.origin, shot.origin))
		_eased_fov = lerpf(_eased_fov, current.fov, weight)
	_update_lift(focus, delta)
	var lifted: Transform3D = _lifted(_eased, focus, _lift)
	fov = _lifted_fov(_eased, lifted, _eased_fov)
	var wanted: Vector3 = lifted.origin + _safe_shift(lifted)
	if _rejoining:
		# Le cadre sûr ne s'applique pas d'un coup : depuis le décor, il téléporterait la caméra.
		var reached: Vector3 = global_position.move_toward(wanted, _glide_speed(global_position, wanted) * delta)
		_rejoin_left -= delta
		# Le plan amorti doit lui aussi avoir rejoint le plan de la zone : sinon la caméra, « arrivée » sur un plan
		# encore au milieu du village, repartirait d'un coup vers le facteur dès la fin du délai (#225).
		var settled: bool = _eased.origin.distance_to(shot.origin) < REJOIN_SETTLED \
				and _eased.basis.get_rotation_quaternion().angle_to(shot.basis.get_rotation_quaternion()) < REJOIN_TURNED
		_rejoining = (reached.distance_to(wanted) > REJOIN_TOLERANCE or not settled) and _rejoin_left > 0.0
		wanted = reached
	global_transform = Transform3D(lifted.basis, wanted)


## Vitesse maximale pour aller de `from` à `to` : celle de la caméra, sauf au retour d'un décor lointain.
func _glide_speed(from: Vector3, to: Vector3) -> float:
	var gap: float = from.distance_to(to)
	_rejoining_far = _rejoining and (_rejoining_far or gap > FAR_SET_DISTANCE)
	return maxf(max_speed, gap * smoothing) if _rejoining_far else max_speed


## Un pas de `from` vers `to` : amorti, mais borné en déplacement et en rotation.
func _glide(from: Transform3D, to: Transform3D, weight: float, delta: float, speed: float) -> Transform3D:
	var step: Vector3 = ((to.origin - from.origin) * weight).limit_length(speed * delta)
	var turn: Basis = from.basis.slerp(to.basis, weight)
	var angle: float = from.basis.get_rotation_quaternion().angle_to(turn.get_rotation_quaternion())
	if angle > max_turn * delta:
		turn = from.basis.slerp(turn, max_turn * delta / angle)
	return Transform3D(turn, from.origin + step)


## Le plan `base` avec la caméra levée de `height`, toujours braquée sur `focus`.
func _lifted(base: Transform3D, focus: Vector3, height: float) -> Transform3D:
	if height <= 0.0:
		return base
	var eye: Vector3 = base.origin + Vector3.UP * height
	return Transform3D(Basis.looking_at(focus - eye, Vector3.UP), eye)


## Champ de la caméra levée : levée, elle voit le facteur de plus loin et de plus haut, son champ se resserre
## pour qu'il garde à l'écran la taille qu'il a dans le plan `base` (#386).
func _lifted_fov(base: Transform3D, lifted: Transform3D, base_fov: float) -> float:
	var seen_from_base: float = _postman_span(base)
	if seen_from_base <= 0.0:
		return base_fov
	var kept: float = minf(_postman_span(lifted) / seen_from_base, 1.0)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) * kept))


## Hauteur du facteur vu depuis `view`, des pieds à la tête, en tangente d'angle : sa taille à l'écran pour un champ donné.
func _postman_span(view: Transform3D) -> float:
	var inverse: Transform3D = view.affine_inverse()
	var feet: Vector3 = inverse * (target.global_position + Vector3.UP * feet_height)
	var head: Vector3 = inverse * (target.global_position + Vector3.UP * head_height)
	if -feet.z < 0.1 or -head.z < 0.1:
		return 0.0
	return absf(head.y / -head.z - feet.y / -feet.z)


## Vrai si un bâtiment se trouve entre `eye` et la tête du facteur.
func _blocked(eye: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var head: Vector3 = target.global_position + Vector3.UP * head_height
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, head, occluder_mask)
	var body: CollisionObject3D = target as CollisionObject3D
	if body != null:
		query.exclude = [body.get_rid()]
	return not space.intersect_ray(query).is_empty()


## Lève la caméra tant qu'un bâtiment cache le facteur ; la redescend quand même plus bas la voie resterait libre.
func _update_lift(focus: Vector3, delta: float) -> void:
	if _blocked(_lifted(_eased, focus, _lift).origin):
		_lift = minf(_lift + lift_speed * delta, max_lift)
	elif _lift > 0.0:
		var lower: float = maxf(_lift - lift_speed * 0.4 * delta, 0.0)
		var margin: float = maxf(lower - 0.5, 0.0)
		if not _blocked(_lifted(_eased, focus, lower).origin) and not _blocked(_lifted(_eased, focus, margin).origin):
			_lift = lower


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
