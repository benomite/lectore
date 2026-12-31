class_name MillCurrents
extends RefCounted

const RIVER: float = 0.55
const TAILRACE: Vector2 = Vector2(0.2, 0.7)
const SPILLWAY: Vector2 = Vector2(0.12, 0.55)
const TOWARD_A_GATE: Vector2 = Vector2(0.22, 0.6)
const FEELS_THE_GATE_FROM: float = 9.0
const STILL_POND: float = 0.05
const BANKS_PUSH: float = 0.35
const NEAR_A_BANK: Vector2 = Vector2(-0.8, -0.15)
const SMALL_GATE_MOUTH: Vector2 = Vector2(14.0, -7.2)
const BIG_GATE_MOUTH: Vector2 = Vector2(1.15, -9.4)
const INTO_THE_INTAKE: Vector2 = Vector2(3.6, -11.3)
const MOUTH_WIDTH: float = 0.75
const IN_THE_CHANNEL: float = 0.6
const FELT: float = 0.1

var works: MillWorks


func _init(mill_works: MillWorks) -> void:
	works = mill_works


func flow_at(spot: Vector2) -> Vector2:
	return _kept_off_the_banks(spot, _pull_of_the_water(spot))


func passage_from(spot: Vector2) -> WaterPassage:
	if _runs_to_the_wheel() and spot.distance_to(BIG_GATE_MOUTH) < MOUTH_WIDTH:
		return WaterPassage.over_the_wheel(works)
	if _runs_to_the_meadow() and spot.distance_to(SMALL_GATE_MOUTH) < MOUTH_WIDTH:
		return WaterPassage.under_the_small_gate(works)
	return null


func _pull_of_the_water(spot: Vector2) -> Vector2:
	if MillPlan.river.distance_to(spot) < 0.0:
		return MillPlan.heading_along(MillPlan.river.line, spot) * RIVER
	if MillPlan.distance_to_line(spot, MillPlan.tailrace) < MillPlan.TAILRACE_HALF_WIDTH:
		return MillPlan.heading_along(MillPlan.tailrace, spot) * lerpf(TAILRACE.x, TAILRACE.y, works.water_on_the_wheel())
	if MillPlan.distance_to_pond(spot) < 0.0:
		return _pull_of_the_gates(spot)
	return MillPlan.heading_along(MillPlan.spillway, spot) * lerpf(SPILLWAY.x, SPILLWAY.y, works.flood)


func _pull_of_the_gates(spot: Vector2) -> Vector2:
	var mouth: Vector2 = Vector2.INF
	if _runs_to_the_meadow():
		mouth = SMALL_GATE_MOUTH if MillPlan.distance_to_line(spot, MillPlan.sluice_channel) < IN_THE_CHANNEL else MillPlan.sluice_channel[0]
	elif _runs_to_the_wheel():
		mouth = BIG_GATE_MOUTH if spot.x < INTO_THE_INTAKE.x + 0.4 else INTO_THE_INTAKE
	if mouth == Vector2.INF:
		return (spot - Vector2(MillPlan.island.x, MillPlan.island.y)).normalized().orthogonal() * STILL_POND
	return spot.direction_to(mouth) * lerpf(TOWARD_A_GATE.y, TOWARD_A_GATE.x, minf(spot.distance_to(mouth) / FEELS_THE_GATE_FROM, 1.0))


func _runs_to_the_meadow() -> bool:
	return works.small_gate > 0.5


func _runs_to_the_wheel() -> bool:
	return works.water_on_the_wheel() > 0.5


static func _kept_off_the_banks(spot: Vector2, flow: Vector2) -> Vector2:
	var nearness: float = smoothstep(NEAR_A_BANK.x, NEAR_A_BANK.y, MillPlan.distance_to_shore(spot))
	if nearness <= 0.0 or spot.distance_to(SMALL_GATE_MOUTH) < MOUTH_WIDTH * 1.5 or spot.distance_to(BIG_GATE_MOUTH) < MOUTH_WIDTH:
		return flow
	var toward_the_bank: Vector2 = _toward_the_bank(spot)
	var along: Vector2 = toward_the_bank.orthogonal()
	var glides: float = flow.length() * (1.0 if along.dot(flow) >= 0.0 else -1.0)
	return flow.lerp(along * glides, nearness if flow.dot(toward_the_bank) > 0.0 else 0.0) - toward_the_bank * BANKS_PUSH * nearness


static func _toward_the_bank(spot: Vector2) -> Vector2:
	return Vector2(MillPlan.distance_to_shore(spot + Vector2(FELT, 0.0)) - MillPlan.distance_to_shore(spot - Vector2(FELT, 0.0)),
			MillPlan.distance_to_shore(spot + Vector2(0.0, FELT)) - MillPlan.distance_to_shore(spot - Vector2(0.0, FELT))).normalized()
