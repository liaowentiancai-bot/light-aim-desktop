extends Node3D
const Catalog = preload("res://scripts/catalog.gd")
const WALLS = [Color("edf0f3"),Color("202731"),Color("747f8b")]
const COLORS = [Color("ed304d"),Color("20b8cf")]
var task: Dictionary
var camera: Camera3D
var normal_material: StandardMaterial3D
var hit_material: StandardMaterial3D
var wall_materials: Array = []
var targets: Array = []
var show_health = false
var rng = RandomNumberGenerator.new()
var sphere: SphereMesh
var env: Environment
var respawn_count = 0
var simulation_time = 0.0
var cover_boxes: Array = []

func setup(selected: Dictionary, settings: Dictionary) -> void:
	task = selected
	rng.randomize()
	show_health = task.motion in ["warm_track","switch"]
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 103
	camera.near = 0.05
	camera.far = 80
	add_child(camera)
	camera.current = true
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var environment_node = WorldEnvironment.new()
	environment_node.environment = env
	add_child(environment_node)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-32,0)
	light.light_energy = 0.85
	light.shadow_enabled = false
	add_child(light)
	_plate(Vector3(0,0,-16),Vector3(45,24,0.1),1.0)
	_plate(Vector3(0,-5.5,0),Vector3(45,0.1,45),0.87)
	_plate(Vector3(-18,0,0),Vector3(0.1,24,45),0.94)
	_plate(Vector3(18,0,0),Vector3(0.1,24,45),0.92)
	_plate(Vector3(0,10,0),Vector3(45,0.1,45),0.98)
	_plate(Vector3(0,0,18),Vector3(45,24,0.1),1.0)
	for x in range(-15,16,3):
		_plate(Vector3(x,0,-15.91),Vector3(0.012,12,0.01),0.95)
	for y in range(-3,7,3):
		_plate(Vector3(0,y,-15.90),Vector3(36,0.012,0.01),0.95)
	if task.motion == "peek":
		# Actual opaque occluders in front of the target, also used by hit testing.
		for x in [-5.4,5.4]:
			_plate(Vector3(x,0,-10.8),Vector3(7.2,8,0.35),0.79)
			cover_boxes.append(AABB(Vector3(x-3.6,-4,-10.975),Vector3(7.2,8,0.35)))
		_plate(Vector3(0,2.4,-10.8),Vector3(3.6,0.16,0.35),0.70)
	sphere = SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = 40
	sphere.rings = 20
	normal_material = _target_material()
	hit_material = _target_material()
	hit_material.albedo_color = Color("42cd6b")
	apply_settings(settings)
	for target_index in range(task.count):
		var node = Node3D.new()
		add_child(node)
		var ball = MeshInstance3D.new()
		ball.mesh = sphere
		node.add_child(ball)
		var t = {
			"node": node, "mesh": ball, "radius": float(task.radius), "vel": Vector3.ZERO,
			"desired": Vector3.ZERO, "turn": 0.0, "phase": 0.0, "hp": 1.0,
			"max_hp": 1.0, "generation": 0,
		}
		targets.append(t)
		respawn(t)

func _target_material() -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

func _plate(p: Vector3, dims: Vector3, shade: float) -> void:
	var node = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = dims
	node.mesh = box
	node.position = p
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = mat
	add_child(node)
	wall_materials.append({"mat":mat,"shade":shade})

func apply_settings(settings: Dictionary) -> void:
	normal_material.albedo_color = COLORS[int(settings.target)]
	env.background_color = WALLS[int(settings.wall)]
	for item in wall_materials:
		item.mat.albedo_color = WALLS[int(settings.wall)] * Color(item.shade,item.shade,item.shade,1)

func respawn(t: Dictionary) -> void:
	respawn_count += 1
	t.generation += 1
	t.radius = task.radius
	if task.motion == "warm_track":
		t.radius = 0.62 if int(t.generation)%2 == 1 else 0.27
	t.max_hp = (1.5 if t.radius > 0.4 else 1.0) if task.motion == "warm_track" else 0.75
	t.hp = t.max_hp
	var occupied = []
	for other in targets:
		if other != t:
			occupied.append(other.node.position)
	if t.node.position.z < 0:
		occupied.append(t.node.position)
	t.node.position = Catalog.random_position(task,occupied,rng)
	t.vel = Vector3(rng.randf_range(1.4,3.2)*(-1 if rng.randf()<0.5 else 1),0,0)
	t.desired = t.vel
	t.turn = rng.randf_range(0.25,0.9)
	t.phase = rng.randf_range(0,TAU)
	if task.motion == "warm_track":
		t.phase = asin(clampf(t.node.position.x/6,-1,1))
		t.phase = PI-t.phase if t.vel.x < 0 else t.phase
	elif task.motion == "peek":
		t.side = -1 if rng.randf()<0.5 else 1
		t.node.position = Vector3(t.side*2.9,0,-12)
		t.wait = rng.randf_range(0.28,1.2)
		t.speed = rng.randf_range(1.3,2.4)
		t.stage = "wait"
		t.peek_hold = rng.randf_range(0.25,0.8)
	t.mesh.scale = Vector3.ONE*t.radius
	_set_hit(t,false)

func _set_hit(t: Dictionary, hit: bool) -> void:
	var mat = hit_material if hit else normal_material
	if t.mesh.material_override != mat:
		t.mesh.material_override = mat

func feedback(aimed: Dictionary, held: bool, tracking: bool) -> void:
	for t in targets:
		_set_hit(t,tracking and held and t == aimed)

func damage(t: Dictionary, seconds: float) -> bool:
	if not show_health or t.is_empty():
		return false
	t.hp = maxf(0,t.hp-seconds)
	if t.hp <= 0.000001:
		respawn(t)
		return true
	return false

func move_targets(delta: float) -> void:
	# Frame-time integration; bounded substeps preserve random events and wall crossings.
	var remaining = maxf(delta,0)
	while remaining > 0.000001:
		var dt = minf(remaining,1.0/240.0)
		remaining -= dt
		simulation_time += dt
		for t in targets:
			_step(t,dt)

func _step(t: Dictionary, dt: float) -> void:
	match task.motion:
		"static": pass
		"warm_track":
			var speed = 2.8 if t.radius > 0.4 else 4.8
			t.phase += speed/6.0*dt
			t.node.position.x = sin(t.phase)*6.0
		"peek": _step_peek(t,dt)
		"switch":
			t.turn -= dt
			if t.turn <= 0:
				t.turn += rng.randf_range(0.25,1.15)
				t.desired = Vector3(rng.randf_range(-4.4,4.4),rng.randf_range(-3.2,3.2),0)
			t.vel = t.vel.move_toward(t.desired,28*dt)
			t.node.position += t.vel*dt
			_reflect(t,task.spread.x,task.spread.y)

func _reflect(t: Dictionary, bx: float, by: float) -> void:
	var p = t.node.position
	if absf(p.x) > bx:
		p.x = signf(p.x)*(2*bx-absf(p.x))
		t.vel.x = -signf(t.node.position.x)*absf(t.vel.x)
		t.desired.x = -signf(t.node.position.x)*absf(t.desired.x)
	if by > 0 and absf(p.y) > by:
		p.y = signf(p.y)*(2*by-absf(p.y))
		t.vel.y = -signf(t.node.position.y)*absf(t.vel.y)
		t.desired.y = -signf(t.node.position.y)*absf(t.desired.y)
	t.node.position = p

func _step_peek(t: Dictionary, dt: float) -> void:
	if t.stage == "wait":
		t.wait -= dt
		if t.wait <= 0: t.stage = "out"
	elif t.stage == "out":
		t.node.position.x = move_toward(t.node.position.x,t.side*0.9,t.speed*dt)
		if absf(t.node.position.x) <= 0.901: t.stage = "hold"
	elif t.stage == "hold":
		t.peek_hold -= dt
		if t.peek_hold <= 0: t.stage = "in"
	else:
		t.node.position.x = move_toward(t.node.position.x,t.side*2.9,t.speed*dt)
		if absf(t.node.position.x) >= 2.899: respawn(t)

func aimed_target() -> Dictionary:
	var origin = camera.global_position
	var direction = -camera.global_basis.z
	var best = {}
	var nearest = INF
	for t in targets:
		var distance = ray_sphere(origin,direction,t.node.global_position,t.radius)
		if distance < nearest:
			var occluded = false
			for box in cover_boxes:
				var intersection = box.intersects_ray(origin,direction)
				if intersection != null and origin.distance_to(intersection) < distance:
					occluded = true
			if not occluded:
				nearest = distance
				best = t
	return best

static func ray_sphere(origin: Vector3, direction: Vector3, center: Vector3, radius: float) -> float:
	var offset = origin-center
	var b = offset.dot(direction)
	var d = b*b-offset.length_squared()+radius*radius
	if d < 0: return INF
	var distance = -b-sqrt(d)
	return distance if distance >= 0 else INF
