extends RefCounted

var tracking = false
var schulte = false
var duration = 60.0
var elapsed = 0.0
var hits = 0
var shots = 0
var errors = 0
var hit_time = 0.0
var fire_time = 0.0
var active = false
var completed = false

func advance(delta: float, firing: bool, touching: bool) -> float:
	if not active or completed:
		return 0.0
	var step = maxf(delta, 0.0)
	if not schulte:
		step = minf(step, maxf(duration - elapsed, 0.0))
	elapsed += step
	if tracking and firing:
		fire_time += step
		if touching:
			hit_time += step
	if not schulte and elapsed >= duration:
		completed = true
		active = false
	return step

func score() -> float:
	if schulte:
		return elapsed
	if tracking:
		return snappedf(hit_time * 100.0, 0.1)
	return float(hits * 100)

func accuracy() -> float:
	if tracking:
		return hit_time / fire_time * 100.0 if fire_time > 0.0 else 0.0
	return float(hits) / shots * 100.0 if shots > 0 else 0.0

func result() -> Dictionary:
	return {"score": score(), "elapsed": elapsed, "accuracy": accuracy(), "hits": hits,
		"shots": shots, "errors": errors, "hit_time": hit_time,
		"date": Time.get_datetime_string_from_system(), "completed": completed}

