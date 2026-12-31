class_name RowingStroke
extends RefCounted

const SECONDS: float = 1.9
const DRIVE: float = 0.4
const OARS_ARE_OUT: float = 0.49
const OARS_DROP_FROM: float = 0.9
const BEGINS_AT: float = 0.6
const SETTLES_IN: float = 1.4
const TAKES_UP_IN: float = 2.6

var phase: float = BEGINS_AT
var effort: float = 0.0


func advance(is_wanted: bool, seconds: float) -> bool:
	if is_wanted and effort <= 0.0:
		phase = BEGINS_AT
	effort = move_toward(effort, 1.0 if is_wanted else 0.0, (TAKES_UP_IN if is_wanted else SETTLES_IN) * seconds)
	if effort <= 0.0:
		return false
	var before: float = phase
	phase = fposmod(phase + seconds / SECONDS, 1.0)
	return phase < before


func pulled() -> float:
	if phase < DRIVE:
		return smoothstep(0.0, DRIVE, phase)
	return 1.0 - smoothstep(DRIVE, 1.0, phase)


func depth() -> float:
	if phase < DRIVE:
		return 1.0
	return maxf(1.0 - smoothstep(DRIVE, OARS_ARE_OUT, phase), smoothstep(OARS_DROP_FROM, 1.0, phase))


func power() -> float:
	return sin(PI * phase / DRIVE) * effort if phase < DRIVE else 0.0
