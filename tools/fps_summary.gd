class_name FpsSummary
extends RefCounted
## Le calcul de `tools/measure_round_fps.gd` (#227) : la moyenne d'images par seconde et le 1er centile
## (la seconde la plus lente sur cent : le 99e centile du temps d'image, en images par seconde).


## Le percentile `p` (0 à 100) d'une liste de nombres déjà triée par ordre croissant.
static func percentile(sorted_values: Array[float], p: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index: int = clampi(int(ceil(p / 100.0 * float(sorted_values.size()))) - 1, 0, sorted_values.size() - 1)
	return sorted_values[index]


## Images par seconde moyennes et du 1er centile, d'après les temps d'image (en secondes).
static func summarize(frame_times: Array[float]) -> Dictionary:
	var sorted: Array[float] = frame_times.duplicate()
	sorted.sort()
	var total: float = 0.0
	for t: float in sorted:
		total += t
	var slowest: float = percentile(sorted, 99.0)
	return {
		"frames": sorted.size(),
		"seconds": total,
		"average_fps": float(sorted.size()) / total if total > 0.0 else 0.0,
		"first_percentile_fps": 1.0 / slowest if slowest > 0.0 else 0.0,
	}
