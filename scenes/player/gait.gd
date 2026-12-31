class_name Gait
extends RefCounted

const WALK: float = 1.65
const WALK_CLIP: float = 1.07
const RUN_CLIP: float = 3.62
const RUNS_FROM: float = 2.3
const STARTS_RUNNING_AFTER: float = 0.55
const GENTLE_PUSH: float = 0.65
const GATHERS_SPEED: float = 5.5
const SLOWS_DOWN: float = 13.0
const LEANS_INTO_THE_TURN: float = 0.035
const LEANS_FORWARD: float = 0.022
const LEAN_RATE: float = 7.0
const MOST_LEAN: float = 0.16
const BLOCKED: float = 0.45

var pace: float = 0.0
var lean: Vector2 = Vector2.ZERO

var _pushed_for: float = 0.0


func advance(push: float, fastest: float, turning: float, delta: float) -> float:
	_pushed_for = _pushed_for + delta if push > GENTLE_PUSH else 0.0
	var wanted: float = 0.0
	if push > 0.0:
		wanted = fastest if _pushed_for > STARTS_RUNNING_AFTER else minf(WALK, fastest)
	var before: float = pace
	pace = move_toward(pace, wanted, (GATHERS_SPEED if wanted > pace else SLOWS_DOWN) * delta)
	var gained: float = (pace - before) / maxf(delta, 0.0001)
	var leaning: Vector2 = Vector2(gained * LEANS_FORWARD, -turning * pace * LEANS_INTO_THE_TURN).limit_length(MOST_LEAN)
	lean = lean.lerp(leaning, minf(1.0, LEAN_RATE * delta))
	return pace


func is_held_back_to(real_pace: float) -> void:
	pace = minf(pace, maxf(real_pace, BLOCKED))


func is_running() -> bool:
	return pace > RUNS_FROM


func clip() -> StringName:
	return &"run" if is_running() else &"walk"


func clip_pace() -> float:
	return pace / (RUN_CLIP if is_running() else WALK_CLIP)
