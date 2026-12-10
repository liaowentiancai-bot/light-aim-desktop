extends SceneTree
const Arena = preload("res://scripts/arena.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Profile = preload("res://scripts/profile.gd")
const Main = preload("res://scripts/main.gd")

func _initialize() -> void:
	call_deferred("_run")

func _arena(id: String):
	var node = Arena.new()
	root.add_child(node)
	node.setup(Catalog.TASKS.filter(func(t): return t.id == id)[0],Profile.DEFAULTS)
	return node

func _run() -> void:
	var p = Profile.new()
	p.file_path = "user://migration-test.json"
	var f = FileAccess.open(p.file_path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"settings":{"crosshair":1},"history":{"six_v1":{"best":{"score":1000},"recent":[{"score":1000}]}}}))
	f.close()
	p.load_profile()
	assert(p.settings.crosshair == 2 and p.settings.cross_size == 3)
	p.settings.cross_size = 4.5
	p.settings.cross_width = 1.5
	p.settings.cross_gap = 3
	p.settings.cross_wide = 1.4
	p.record("six_v2",{"score":100,"completed":true},false)
	assert(p.save())
	var copy = Profile.new()
	copy.file_path = p.file_path
	copy.load_profile()
	for key in p.settings: assert(is_equal_approx(float(copy.settings[key]),float(p.settings[key])))
	assert(copy.history.has("six_v1") and copy.history.has("six_v2"))
	var six = _arena("six")
	assert(six.targets.size() == 6 and six.targets[0].radius < 0.65/3)
	for target in six.targets:
		var position = target.node.position
		six.move_targets(0.25)
		assert(target.node.position == position)
	six.free()
	var final_positions = []
	for fps in [30,60,144,240]:
		var warm = _arena("track_warmup")
		var t = warm.targets[0]
		t.phase = 0.0
		t.node.position.x = 0.0
		var r = t.radius
		for frame in range(fps*12):
			var before = t.node.position
			warm.move_targets(1.0/fps)
			assert(t.node.position.distance_to(before) <= 2.801/fps)
		assert(t.radius == r and t.hp == t.max_hp)
		final_positions.append(t.node.position.x)
		assert(not warm.damage(t,0.5))
		assert(is_equal_approx(t.hp,1.0))
		assert(warm.damage(t,1.0))
		assert(t.radius < r and t.hp == t.max_hp)
		warm.free()
	for x in final_positions: assert(absf(x-final_positions[0]) < 0.0001)
	# Switching targets should move continuously and stay inside their own bounds.
	var switching = _arena("switch")
	assert(switching.targets.size() == 3)
	for frame in range(60 * 5):
		var previous = switching.targets.map(func(target): return target.node.position)
		switching.move_targets(1.0 / 60)
		for index in range(switching.targets.size()):
			var position = switching.targets[index].node.position
			assert(absf(position.x) <= 5.001 and absf(position.y) <= 2.001)
			assert(position.distance_to(previous[index]) < 0.10)
	switching.free()
	var peek = _arena("peek")
	var hidden = peek.targets[0]
	peek.camera.look_at(hidden.node.global_position)
	assert(peek.aimed_target().is_empty())
	hidden.node.position.x = 0.9
	peek.camera.look_at(hidden.node.global_position)
	assert(peek.aimed_target() == hidden)
	peek.free()
	# Integrate real app input, hit duration, pause, restart, and result versioning.
	var app = Main.new()
	root.add_child(app)
	app.auto_test = true
	app.set_process(false)
	app.profile.file_path = "user://integration-test.json"
	app.profile.settings = Profile.DEFAULTS.duplicate()
	app.profile.settings.volume = 0
	app.profile.history = {}
	app._start_task(Catalog.TASKS.filter(func(t): return t.id == "track_warmup")[0])
	app._begin_countdown()
	app._process(3.1)
	var tracked = app.targets[0]
	app.camera.look_at(tracked.node.global_position)
	app._process(0.01)
	assert(tracked.hp == tracked.max_hp)
	var press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	app._input(press)
	app.camera.look_at(tracked.node.global_position)
	app._process(0.01)
	assert(tracked.hp < tracked.max_hp and app.session.hit_time > 0)
	var hp = tracked.hp
	var position = tracked.node.position
	var elapsed = app.session.elapsed
	app._pause()
	app._process(10)
	assert(tracked.hp == hp and tracked.node.position == position and app.session.elapsed == elapsed)
	app._show_settings("paused")
	app.profile.settings.crosshair = 1
	app.profile.settings.cross_size = 2
	app.profile.settings.target = 0
	app._close_settings()
	app._continue_training()
	app._process(3.1)
	assert(app.cross.kind == 1 and app.cross.length_px == 2)
	assert(app.world.normal_material.albedo_color == Arena.COLORS[0])
	app._restart()
	assert(app.session.hit_time == 0 and app.session.elapsed == 0 and app.targets[0].hp == app.targets[0].max_hp)
	assert(app.profile.history.is_empty())
	app._begin_countdown()
	app._process(3.1)
	app._process(60)
	assert(app.state == "results" and app.profile.history.has("track_warmup_v2"))
	app._start_schulte(3)
	assert(app._history_key() == "schulte_3_v1")
	app.free()
	print("REVISION_OK: crosshair migration/persistence, static targets, 30/60/144/240 FPS continuity, HP, target switching, cover occlusion, real input/pause/settings/restart/history")
	quit()
