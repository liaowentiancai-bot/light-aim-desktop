extends RefCounted

# Generic drills and their independent geometry and motion parameters.
const TASKS = [
	{"id":"warmup", "group":0, "name":"热身", "note":"三个大目标 · 轻松找回手感", "count":3, "radius":0.65, "spread":Vector2(6,3), "motion":"static"},
	{"id":"six", "group":2, "name":"六目标", "note":"六个细小静态目标 · 精准停住", "count":6, "radius":0.14, "spread":Vector2(5.5,2.8), "motion":"static"},
	{"id":"peek", "group":0, "name":"出掩体定位", "note":"目标从掩体侧面露出 · 反应与微调", "count":1, "radius":0.23, "spread":Vector2(2.4,0), "motion":"peek"},
	{"id":"track_warmup", "group":1, "name":"跟枪热身", "note":"水平移动 · 大球慢、小球快", "count":1, "radius":0.65, "spread":Vector2(6,0), "motion":"warm_track"},
	{"id":"switch", "group":1, "name":"多目标切换", "note":"击破一个，再跟稳下一个 · 绿色血条", "count":3, "radius":0.38, "spread":Vector2(5,2), "motion":"switch"},
]

static func sensitivity_radians(raw_delta: Vector2, sensitivity: float) -> Vector2:
	# Light Aim uses a fixed angular coefficient per relative mouse count.
	return raw_delta * deg_to_rad(0.07 * sensitivity)

static func random_position(task: Dictionary, occupied: Array, rng: RandomNumberGenerator) -> Vector3:
	var p = Vector3.ZERO
	for attempt in range(120):
		p = Vector3(rng.randf_range(-task.spread.x, task.spread.x), rng.randf_range(-task.spread.y, task.spread.y), -12.0)
		var clear = true
		for other in occupied:
			if p.distance_to(other) < task.radius * 2.5:
				clear = false
		if clear:
			return p
	return p
