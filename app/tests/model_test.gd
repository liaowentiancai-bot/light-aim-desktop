extends SceneTree
const Session = preload("res://scripts/session.gd")
const Profile = preload("res://scripts/profile.gd")
const Catalog = preload("res://scripts/catalog.gd")

func _initialize() -> void:
	var s = Session.new()
	s.tracking = true
	s.active = true
	s.advance(10,true,true)
	s.active = false
	s.advance(100,true,true)
	assert(s.elapsed == 10 and s.hit_time == 10)
	s.active = true
	s.advance(100,true,true)
	assert(s.completed and s.elapsed == 60 and s.score() == 6000)
	s.advance(10,true,true)
	assert(s.score() == 6000)
	var empty = Session.new()
	assert(empty.accuracy() == 0 and empty.score() == 0)
	var p = Profile.new()
	p.file_path = "user://unit-profile.json"
	p.record("test",{"completed":false,"score":9999},false)
	assert(p.history.is_empty())
	for value in [1000,100,200,300,400]:
		p.record("test",{"completed":true,"score":value},false)
	assert(p.history.test.best.score == 1000)
	assert(p.history.test.recent.size() == 4 and p.average("test") == 250)
	for value in [12,10,14,16,20]:
		p.record("schulte",{"completed":true,"score":value},true)
	assert(p.history.schulte.best.score == 10 and p.average("schulte") == 15)
	assert(p.save())
	assert(p.save()) # Existing file replacement must work on Windows.
	var reloaded = Profile.new()
	reloaded.file_path = p.file_path
	reloaded.load_profile()
	assert(reloaded.history.test.best.score == 1000)
	assert(reloaded.average("test") == 250)
	var rng = RandomNumberGenerator.new()
	rng.seed = 123
	for task in Catalog.TASKS:
		for run in range(100):
			var occupied = []
			for index in range(task.count):
				var position = Catalog.random_position(task,occupied,rng)
				assert(absf(position.x) <= task.spread.x and absf(position.y) <= task.spread.y)
				for old in occupied:
					assert(position.distance_to(old) >= task.radius*2.5)
				occupied.append(position)
	var turn = Catalog.sensitivity_radians(Vector2(1000,0),0.35)
	assert(is_equal_approx(rad_to_deg(turn.x),24.5))
	var split = Catalog.sensitivity_radians(Vector2(100,0),0.35)*10
	assert(turn.is_equal_approx(split))
	print("MODEL_OK: pause, timer boundary, scoring, best/recent, persistence, spawns, sensitivity")
	quit()

