extends Node

const Profile = preload("res://scripts/profile.gd")
const Session = preload("res://scripts/session.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Chart = preload("res://scripts/chart.gd")
const Arena = preload("res://scripts/arena.gd")
const HealthOverlay = preload("res://scripts/health_overlay.gd")
const Crosshair = preload("res://scripts/crosshair.gd")
const INK = Color("202a32")
const MUTED = Color("677787")
const ACCENT = Color("13abc1")
const TARGET_COLORS = [Color("ee344d"), Color("29c3d7")]
const WALL_COLORS = [Color("f3f4f5"), Color("161a20"), Color("777d85")]

var profile = Profile.new()
var session
var rng = RandomNumberGenerator.new()
var state = "lobby"
var page: Control
var ui: CanvasLayer
var theme: Theme
var font: SystemFont
var category = -1
var task = {}
var world: Node3D
var camera: Camera3D
var wall_materials: Array = []
var targets: Array = []
var sphere: SphereMesh
var normal_material: StandardMaterial3D
var hit_material: StandardMaterial3D
var hud: Label
var countdown_label: Label
var cross: Control
var countdown = 3.0
var held = false
var tone_clock = 0.0
var effect: AudioStreamPlayer
var shot_audio: AudioStreamPlayer
var tones = {}
var schulte_size = 3
var schulte_numbers: Array = []
var schulte_next = 1
var schulte_grid: GridContainer
var pause_origin = "running"
var settings_origin = "lobby"
var sensitivity_box: SpinBox
var auto_test = false
var cross_preview: Control
var cross_advanced: Control
var cross_advanced_button: Button
var hud_clock = 0.0

func _ready() -> void:
	rng.randomize()
	profile.load_profile()
	Input.use_accumulated_input = false
	DisplayServer.window_set_min_size(Vector2i(960,640))
	get_window().title = "Light Aim · 轻量练枪"
	_build_theme()
	_make_audio()
	ui = CanvasLayer.new()
	add_child(ui)
	_apply_display()
	_show_lobby()
	get_window().focus_exited.connect(_focus_lost)
	get_viewport().size_changed.connect(func():
		if is_instance_valid(cross): cross.queue_redraw()
		if is_instance_valid(cross_preview): cross_preview.queue_redraw())
	if "--smoke-test" in OS.get_cmdline_user_args():
		auto_test = true
		call_deferred("_smoke_test")
	elif "--visual-test" in OS.get_cmdline_user_args():
		auto_test = true
		call_deferred("_visual_test")
	elif "--benchmark-test" in OS.get_cmdline_user_args():
		auto_test = true
		call_deferred("_benchmark_test")

func _build_theme() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", INK)
	for type in ["Button", "OptionButton", "LineEdit"]:
		theme.set_color("font_color", type, INK)
		theme.set_color("font_hover_color", type, INK)
		theme.set_color("font_pressed_color", type, ACCENT)
		theme.set_stylebox("normal", type, _box(Color.WHITE,Color("dfe6e9")))
		theme.set_stylebox("hover", type, _box(Color("f0fafc"),ACCENT))
		theme.set_stylebox("pressed", type, _box(Color("e5f7fa"),ACCENT))
		theme.set_stylebox("focus", type, _box(Color(0,0,0,0),ACCENT))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hover_color", "PopupMenu", INK)
	theme.set_stylebox("panel", "PopupMenu", _box(Color.WHITE,Color("dfe6e9")))
	theme.set_stylebox("hover", "PopupMenu", _box(Color("e5f7fa"),ACCENT))

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func _new_page(background = true) -> Control:
	if is_instance_valid(page):
		ui.remove_child(page)
		page.queue_free()
	page = Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = theme
	ui.add_child(page)
	if background:
		var bg = ColorRect.new()
		bg.color = Color.WHITE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(bg)
	return page

func _label(text: String, size_px = 18, color = INK) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color",color)
	return l

func _button(text: String, action: Callable, min_height = 52) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size.y = min_height
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

func _margin(parent: Control, amount = 36) -> MarginContainer:
	var m = MarginContainer.new()
	parent.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_"+edge,amount)
	return m

func _vbox(parent: Node, spacing = 16) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", spacing)
	parent.add_child(v)
	return v

func _spacer(parent: Node) -> Control:
	var c = Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func _center_panel(width = 520) -> VBoxContainer:
	var center = CenterContainer.new()
	page.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e1e7eb")))
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	return _vbox(panel,16)

func _logo(parent: Node, dimension = 260) -> void:
	var rect = TextureRect.new()
	rect.texture = preload("res://assets/icon.png")
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(dimension,dimension)
	parent.add_child(rect)

func _clear_world() -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
		world = null
	targets.clear()
	wall_materials.clear()
	held = false
	effect.stop()
	shot_audio.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _show_lobby() -> void:
	state = "lobby"
	category = -1
	Engine.max_fps = 60
	_clear_world()
	var content = _menu_shell("训练大厅", "选一个项目，开始今天的练习。")
	var hero = PanelContainer.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e2e9ed")))
	content.add_child(hero)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",28)
	hero.add_child(row)
	var intro = _vbox(row,14)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer(intro)
	intro.add_child(_label("专注每一次瞄准",15,ACCENT))
	intro.add_child(_label("Light Aim",46))
	intro.add_child(_label("只需比之前的自己，强一点。",19,MUTED))
	var quick = HBoxContainer.new()
	quick.add_theme_constant_override("separation",12)
	intro.add_child(quick)
	quick.add_child(_primary_button("开始热身  →",func(): _start_task(Catalog.TASKS[0])))
	quick.add_child(_button("调整准星",func(): _show_settings("lobby")))
	_spacer(intro)
	var art = CenterContainer.new()
	art.custom_minimum_size.x = 250
	row.add_child(art)
	_logo(art,245)
	var section = HBoxContainer.new()
	content.add_child(section)
	section.add_child(_label("从你的目标出发",21))
	_spacer(section)
	section.add_child(_label("%d 项练枪 · 4 种专注难度" % Catalog.TASKS.size(),14,MUTED))
	var cards = GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation",14)
	cards.add_theme_constant_override("v_separation",14)
	content.add_child(cards)
	var descriptions = ["大目标热身 · 掩体反应", "水平移动 · 多目标切换", "短距离修正 · 小目标控制", "舒尔特方块 · 3 × 3 至 6 × 6"]
	for i in range(4):
		var index = i
		var button = _button(["01  定位","02  跟枪","03  微调","04  专注"][i]+"\n"+descriptions[i],func(): _show_category(index),85)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(button)
	var bottom = HBoxContainer.new()
	content.add_child(bottom)
	bottom.add_child(_label("成绩自动保存在本机",14,MUTED))
	_spacer(bottom)
	bottom.add_child(_label("0.2 体验版",14,MUTED))

func _primary_button(text: String, action: Callable) -> Button:
	var b = _button(text,action)
	b.add_theme_stylebox_override("normal",_box(Color("163b49"),Color("163b49")))
	b.add_theme_stylebox_override("hover",_box(Color("20576a"),Color("20576a")))
	b.add_theme_color_override("font_color",Color.WHITE)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	return b

func _menu_shell(title: String, subtitle: String) -> VBoxContainer:
	_new_page()
	page.get_child(0).color = Color("f3f6f8")
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",28)
	_margin(page,26).add_child(row)
	var rail_panel = PanelContainer.new()
	rail_panel.custom_minimum_size.x = 205
	rail_panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e0e7ec")))
	row.add_child(rail_panel)
	var rail = _vbox(rail_panel,12)
	rail.add_child(_label("Light Aim",26))
	rail.add_child(_label("轻量练枪",13,MUTED))
	var gap = Control.new()
	gap.custom_minimum_size.y = 16
	rail.add_child(gap)
	rail.add_child(_button("训练大厅",_show_lobby,45))
	var categories = ["定位", "跟枪", "微调", "专注"]
	for i in range(4):
		var index = i
		var b = _button(categories[i]+"     →",func(): _show_category(index),48)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if category == i and state == "category":
			b.add_theme_stylebox_override("normal",_box(Color("e5f5f8"),Color("9edce5")))
			b.add_theme_color_override("font_color",Color("087d92"))
		rail.add_child(b)
	_spacer(rail)
	rail.add_child(_button("训练记录",_show_history,44))
	rail.add_child(_button("设置",func(): _show_settings("lobby"),44))
	rail.add_child(_button("退出到桌面",func(): get_tree().quit(),44))
	rail.add_child(_label("无需注册 · 离线可用",12,MUTED))
	var content = _vbox(row,20)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_label(title,30))
	content.add_child(_label(subtitle,16,MUTED))
	return content

func _show_category(index: int) -> void:
	_clear_world()
	category = index
	state = "category"
	Engine.max_fps = 60
	var names = ["定位", "跟枪", "微调", "专注"]
	var intro = ["快速找到目标，精准完成每一次点击。", "跟随移动，及时应对变向。", "控制最后一小段距离。", "依次找到数字，保持专注。"]
	var col = _menu_shell(names[index],intro[index])
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list = _vbox(scroll,12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if index == 3:
		for n in [3,4,5,6]:
			var dim = n
			_task_card(list,"%d × %d 舒尔特方块"%[n,n],"依次点击 1—%d · 点过的数字不做标记"%(n*n),"完成计时",func(): _start_schulte(dim))
		col.add_child(_label("正确与误点仅用短音效反馈，音量可在设置中调整。",14,MUTED))
	else:
		for item in Catalog.TASKS:
			if item.group == index:
				var selected = item
				_task_card(list,item.name,item.note,"60 秒",func(): _start_task(selected))
		col.add_child(_label("点击项目 → 单击准备 → 3 秒倒计时；ESC 可随时暂停。",14,MUTED))

func _task_card(parent: Node, title: String, note: String, duration: String, action: Callable) -> void:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e0e7ec")))
	parent.add_child(panel)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	panel.add_child(row)
	var col = _vbox(row,6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_label(title,20))
	col.add_child(_label(note,14,MUTED))
	var action_col = _vbox(row,5)
	var time_label = _label(duration,12,MUTED)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_col.add_child(time_label)
	action_col.add_child(_button("开始  →",action,42))

func _start_task(selected: Dictionary) -> void:
	task = selected.duplicate()
	session = Session.new()
	session.tracking = task.group == 1
	_clear_world()
	_build_world()
	# Retain headroom for responsive input without rendering thousands of idle frames.
	var refresh_hz = 60.0
	if DisplayServer.get_name() != "headless":
		refresh_hz = maxf(60,DisplayServer.screen_get_refresh_rate())
	Engine.max_fps = maxi(240,ceili(refresh_hz*2))
	state = "ready"
	_build_training_ui()

func _start_schulte(n: int) -> void:
	task = {"id":"schulte_%d" % n,"name":"舒尔特 %d × %d" % [n,n],"group":3}
	schulte_size = n
	schulte_next = 1
	schulte_numbers = range(1,n*n+1)
	schulte_numbers.shuffle()
	session = Session.new()
	session.schulte = true
	_clear_world()
	state = "ready"
	_build_training_ui()

func _build_world() -> void:
	world = Arena.new()
	add_child(world)
	world.setup(task,profile.settings)
	camera = world.camera
	targets = world.targets
	normal_material = world.normal_material
	hit_material = world.hit_material
	wall_materials = world.wall_materials

func _respawn(target: Dictionary) -> void:
	world.respawn(target)

func _build_training_ui() -> void:
	_new_page(session.schulte)
	hud = _label("",18)
	hud.position = Vector2(28,20)
	page.add_child(hud)
	if not session.schulte:
		hud.add_theme_color_override("font_color",Color.WHITE if profile.settings.wall != 0 else INK)
		cross = Crosshair.new()
		cross.configure(profile.settings)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(cross)
		cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var health = HealthOverlay.new()
		health.arena = world
		health.font = font
		health.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(health)
		health.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif state == "running":
		_build_schulte_grid()
	if state in ["ready","countdown"]:
		var center = CenterContainer.new()
		page.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box = PanelContainer.new()
		box.add_theme_stylebox_override("panel",_box(Color(1,1,1,0.97),Color("dfe6e9")))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(box)
		var col = _vbox(box,15)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_label(task.name,26))
		countdown_label = _label("单击屏幕开始",32,ACCENT)
		countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(countdown_label)
		col.add_child(_label("3 秒准备时间 · ESC 暂停",16,MUTED))
	_update_hud()

func _build_schulte_grid() -> void:
	var center = CenterContainer.new()
	page.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	schulte_grid = GridContainer.new()
	schulte_grid.columns = schulte_size
	schulte_grid.add_theme_constant_override("h_separation",0)
	schulte_grid.add_theme_constant_override("v_separation",0)
	center.add_child(schulte_grid)
	var cell = mini(100, 504 / schulte_size)
	for number in schulte_numbers:
		var b = Button.new()
		b.text = str(number)
		b.custom_minimum_size = Vector2(cell,cell)
		b.add_theme_font_size_override("font_size",30)
		b.focus_mode = Control.FOCUS_NONE
		var style = _box(Color.WHITE,Color("c5cdd2"))
		style.set_corner_radius_all(0)
		for kind in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(kind,style)
		for kind in ["font_color","font_hover_color","font_pressed_color"]:
			b.add_theme_color_override(kind,INK)
		b.button_down.connect(_schulte_click.bind(number))
		schulte_grid.add_child(b)

func _begin_countdown() -> void:
	state = "countdown"
	countdown = 3.0
	held = false
	session.active = false
	if not session.schulte:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_training_ui()
	countdown_label.text = "3"

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		match state:
			"running", "countdown", "ready": _pause()
			"paused": _continue_training()
			"settings": _close_settings()
			"category", "history", "results": _show_lobby()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and state in ["running","countdown"] and not session.schulte:
		var rotation_delta = Catalog.sensitivity_radians(event.screen_relative,profile.settings.sens)
		camera.rotation.y -= rotation_delta.x
		camera.rotation.x = clampf(camera.rotation.x-rotation_delta.y,deg_to_rad(-85),deg_to_rad(85))
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if state == "ready" and event.pressed:
			_begin_countdown()
			get_viewport().set_input_as_handled()
		elif state == "running" and not session.schulte:
			held = event.pressed
			if event.pressed and not session.tracking:
				session.shots += 1
				var target = _aimed_target()
				if not target.is_empty():
					session.hits += 1
					_play("hit")
					_respawn(target)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if state == "countdown":
		countdown -= delta
		if countdown <= 0:
			state = "running"
			session.active = true
			_build_training_ui()
		else:
			countdown_label.text = str(ceili(countdown))
	elif state == "running":
		var dt = delta if session.schulte else minf(delta,maxf(0,60-session.elapsed))
		if not session.schulte:
			_move_targets(dt)
		var aimed = {} if session.schulte else _aimed_target()
		session.advance(dt,held,not aimed.is_empty())
		if not session.schulte:
			world.feedback(aimed,held,session.tracking)
			if session.tracking:
				if held and not aimed.is_empty() and world.show_health:
					# Do not score hit time beyond the target's remaining health.
					session.hit_time -= maxf(0,dt-aimed.hp)
					if world.damage(aimed,dt):
						session.hits += 1
				tone_clock -= dt
				if held and tone_clock <= 0:
					tone_clock = 0.09
					_play("shot")
					if not aimed.is_empty(): _play("tracking")
		hud_clock -= delta
		if hud_clock <= 0:
			hud_clock = 0.1
			_update_hud()
		if session.completed: _finish()

func _aimed_target() -> Dictionary:
	return world.aimed_target()

func _move_targets(dt: float) -> void:
	world.move_targets(dt)

func _schulte_click(number: int) -> void:
	if state != "running":
		return
	if number == schulte_next:
		schulte_next += 1
		_play("hit")
		if schulte_next > schulte_size * schulte_size:
			session.completed = true
			session.active = false
			_finish()
	else:
		session.errors += 1
		_play("error")

func _update_hud() -> void:
	if not is_instance_valid(hud):
		return
	if session.schulte:
		hud.text = "%s     用时 %.1f 秒                              ESC 暂停" % [task.name,session.elapsed]
	else:
		hud.text = "%s     剩余 %02d 秒     得分 %.0f     命中率 %.1f%%     ESC 暂停" % [task.name,ceili(maxf(0,60-session.elapsed)),session.score(),session.accuracy()]

func _pause() -> void:
	pause_origin = state
	session.active = false
	state = "paused"
	held = false
	effect.stop()
	shot_audio.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_pause_menu()

func _build_pause_menu() -> void:
	_new_page(false)
	var dim = ColorRect.new()
	dim.color = Color(0.1,0.14,0.18,0.70)
	page.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col = _center_panel(430)
	col.add_child(_label("训练已暂停",28))
	col.add_child(_label(task.name,16,MUTED))
	col.add_child(_button("重新开始",_restart))
	col.add_child(_button("继续训练",_continue_training))
	col.add_child(_button("设置",func(): _show_settings("paused")))
	col.add_child(_button("返回大厅",_show_lobby))
	col.add_child(_button("退出到桌面",func(): get_tree().quit()))

func _restart() -> void:
	if session.schulte:
		_start_schulte(schulte_size)
	else:
		_start_task(task)

func _continue_training() -> void:
	if pause_origin == "ready":
		state = "ready"
		_build_training_ui()
	else:
		_begin_countdown()

func _focus_lost() -> void:
	if not auto_test and state in ["running","countdown"]:
		_pause()

func _finish() -> void:
	held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	effect.stop()
	shot_audio.stop()
	profile.record(_history_key(),session.result(),session.schulte)
	profile.save()
	state = "results"
	_show_results()

func _history_key() -> String:
	return task.id + ("_v1" if session.schulte else "_v2")

func _show_results() -> void:
	_clear_world()
	_new_page()
	page.get_child(0).color = Color("f3f6f8")
	Engine.max_fps = 60
	var col = _vbox(_margin(page,48),20)
	col.add_child(_label("训练完成",34))
	col.add_child(_label(task.name,22,MUTED))
	var entry = profile.history[_history_key()]
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	col.add_child(row)
	if session.schulte:
		_stat(row,"本次用时","%.2f 秒" % session.elapsed)
		_stat(row,"历史最快","%.2f 秒" % entry.best.score)
		_stat(row,"最近四次平均用时","%.2f 秒" % profile.average(_history_key()))
		_stat(row,"误点次数",str(session.errors))
	else:
		_stat(row,"本次成绩","%.0f" % session.score())
		_stat(row,"历史最高","%.0f" % entry.best.score)
		_stat(row,"最近四次平均","%.1f" % profile.average(_history_key()))
		_stat(row,"本次命中率","%.1f%%" % session.accuracy())
		_add_chart(col,entry.recent)
	col.add_child(_label("已完成 %d 次记录参与最近平均（最多四次）" % entry.recent.size(),15,MUTED))
	if not profile.save_error.is_empty():
		col.add_child(_label(profile.save_error,16,Color("d53b4c")))
	_spacer(col)
	col.add_child(_primary_button("再练一次",_restart))
	col.add_child(_button("返回大厅",_show_lobby))

func _stat(parent: Node, title: String, value: String) -> void:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e1e7eb")))
	parent.add_child(panel)
	var col = _vbox(panel,16)
	col.add_child(_label(title,16,MUTED))
	col.add_child(_label(value,30))

func _add_chart(parent: Node, recent: Array) -> void:
	var chart = Chart.new()
	chart.font = font
	for r in recent:
		chart.values.append(r.score)
	chart.custom_minimum_size.y = 235
	parent.add_child(chart)
	chart.resized.connect(chart.queue_redraw)

func _show_history() -> void:
	state = "history"
	_clear_world()
	Engine.max_fps = 60
	var col = _menu_shell("训练记录","每个项目独立保存 · 最近四次包含最新一次")
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var entries = _vbox(scroll,14)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all_tasks = Catalog.TASKS.duplicate()
	for n in [3,4,5,6]:
		all_tasks.append({"id":"schulte_%d"%n,"name":"舒尔特 %d × %d"%[n,n]})
	var found = false
	for item in all_tasks:
		var schulte = item.id.begins_with("schulte")
		for version in (["_v1"] if schulte else ["_v2","_v1"]):
			var key = item.id+version
			if not profile.history.has(key): continue
			found = true
			var data = profile.history[key]
			var panel = PanelContainer.new()
			panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e1e7eb")))
			entries.add_child(panel)
			var card = _vbox(panel,12)
			var suffix = "（0.1 记录）" if version == "_v1" and not schulte else ""
			card.add_child(_label(item.name+suffix,20))
			var label = "历史最快 %.2f 秒 · 最近平均 %.2f 秒" if schulte else "历史最高 %.0f · 最近平均 %.1f"
			card.add_child(_label(label % [data.best.score,profile.average(key)],16,MUTED))
			if not schulte: _add_chart(card,data.recent)
	if not found:
		entries.add_child(_label("完成第一次训练后，成绩会保存在这里。",20,MUTED))
	col.add_child(_label("旧版练枪记录单独保留；新版本的目标难度与旧版不同。",14,MUTED))

func _show_settings(origin: String) -> void:
	settings_origin = origin
	state = "settings"
	_new_page()
	page.get_child(0).color = Color("f3f6f8")
	var outer = _vbox(_margin(page,32),16)
	var header = HBoxContainer.new()
	outer.add_child(header)
	header.add_child(_label("设置",30))
	_spacer(header)
	header.add_child(_primary_button("保存并返回",_close_settings))
	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation",24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(columns)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scroll)
	var col = _vbox(scroll,13)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_label("鼠标",21))
	var sensitivity_row = HBoxContainer.new()
	col.add_child(sensitivity_row)
	var sensitivity_label = _label("视角灵敏度",18)
	sensitivity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sensitivity_row.add_child(sensitivity_label)
	sensitivity_box = SpinBox.new()
	sensitivity_box.min_value = 0.001
	sensitivity_box.max_value = 100
	sensitivity_box.step = 0.001
	sensitivity_box.value = profile.settings.sens
	sensitivity_box.custom_minimum_size.x = 145
	sensitivity_row.add_child(sensitivity_box)
	sensitivity_box.value_changed.connect(func(v): profile.settings.sens=v)
	var sensitivity_note = _label("调高数值可让相同鼠标位移转过更大的角度。",13,MUTED)
	sensitivity_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sensitivity_note)
	col.add_child(_label("准星",21))
	_setting_option(col,"样式",["圆点","实心十字","中心留白十字"],"crosshair")
	_setting_option(col,"颜色",["白色","红色","青蓝色"],"crosscolor")
	_setting_slider(col,"大小", "cross_size",1,8,0.5)
	cross_advanced_button = _button("展开十字细调  +",func(): cross_advanced.visible = not cross_advanced.visible,38)
	col.add_child(cross_advanced_button)
	cross_advanced = _vbox(col,12)
	cross_advanced.visible = false
	cross_advanced.visibility_changed.connect(func():
		if is_instance_valid(cross_advanced_button) and is_instance_valid(cross_advanced):
			cross_advanced_button.text = "收起十字细调  −" if cross_advanced.visible else "展开十字细调  +")
	_setting_slider(cross_advanced,"线条粗细","cross_width",1,3,0.5)
	_setting_slider(cross_advanced,"中心间隙","cross_gap",1,5,0.5)
	_setting_slider(cross_advanced,"横向宽度","cross_wide",1,2,0.1)
	col.add_child(_label("训练画面与声音",21))
	_setting_option(col,"背景墙",["白色","黑色","灰色"],"wall")
	_setting_option(col,"目标",["红色","青蓝色"],"target")
	_setting_slider(col,"音量","volume",0,1,0.01)
	var full = CheckButton.new()
	full.text = "全屏显示"
	full.button_pressed = profile.settings.fullscreen
	full.toggled.connect(func(v): profile.settings.fullscreen=v; _apply_display())
	col.add_child(full)
	var preview_panel = PanelContainer.new()
	preview_panel.custom_minimum_size.x = 320
	preview_panel.add_theme_stylebox_override("panel",_box(Color.WHITE,Color("e0e7ec")))
	columns.add_child(preview_panel)
	var preview_col = _vbox(preview_panel,16)
	preview_col.add_child(_label("准星实时预览",21))
	preview_col.add_child(_label("按实际显示大小预览",14,MUTED))
	var preview_stage = PanelContainer.new()
	preview_stage.custom_minimum_size = Vector2(280,230)
	preview_stage.add_theme_stylebox_override("panel",_box(Color("d5dee5"),Color("d5dee5")))
	preview_col.add_child(preview_stage)
	cross_preview = Crosshair.new()
	cross_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_stage.add_child(cross_preview)
	cross_preview.resized.connect(cross_preview.queue_redraw)
	preview_col.add_child(_label("先选样式，再调大小。",16))
	preview_col.add_child(_label("十字可进一步调整粗细、\n留白间隙与横向宽度。",14,MUTED))
	preview_col.add_child(_button("恢复默认准星",_reset_crosshair,42))
	_spacer(preview_col)
	preview_col.add_child(_label("音量为 0 时静音\n设置自动保存在本机",13,MUTED))
	_refresh_cross_preview()

func _setting_slider(parent: Node, title: String, key: String, low: float, high: float, step: float) -> void:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	row.custom_minimum_size.y = 35
	parent.add_child(row)
	var label = _label(title,16)
	label.custom_minimum_size.x = 95
	row.add_child(label)
	var slider = HSlider.new()
	slider.min_value=low
	slider.max_value=high
	slider.step=step
	slider.value=profile.settings[key]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value = _label("%d%%"%(slider.value*100) if key == "volume" else "%.1f"%slider.value,14,MUTED)
	value.custom_minimum_size.x = 45
	row.add_child(value)
	slider.value_changed.connect(func(v): profile.settings[key]=v; value.text="%d%%"%(v*100) if key=="volume" else "%.1f"%v; _refresh_cross_preview())

func _refresh_cross_preview() -> void:
	if is_instance_valid(cross_preview): cross_preview.configure(profile.settings)
	if is_instance_valid(cross_advanced_button):
		cross_advanced_button.visible = int(profile.settings.crosshair) != 0
		if int(profile.settings.crosshair) == 0: cross_advanced.visible = false

func _reset_crosshair() -> void:
	for key in ["crosshair","crosscolor","cross_size","cross_width","cross_gap","cross_wide"]:
		profile.settings[key] = Profile.DEFAULTS[key]
	_show_settings(settings_origin)

func _setting_option(parent: Node, title: String, choices: Array, key: String) -> void:
	var row = HBoxContainer.new()
	parent.add_child(row)
	var label = _label(title,18)
	label.custom_minimum_size.x = 95
	row.add_child(label)
	var select = OptionButton.new()
	for text in choices:
		select.add_item(text)
	select.select(profile.settings[key])
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select.item_selected.connect(func(i): profile.settings[key]=i; _refresh_cross_preview())
	row.add_child(select)

func _close_settings() -> void:
	sensitivity_box.apply()
	profile.save()
	if settings_origin == "paused":
		if is_instance_valid(world): world.apply_settings(profile.settings)
		state = "paused"
		_build_pause_menu()
	elif settings_origin == "category":
		_show_category(category)
	else:
		_show_lobby()

func _apply_display() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if profile.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func _make_audio() -> void:
	effect = AudioStreamPlayer.new()
	shot_audio = AudioStreamPlayer.new()
	add_child(effect)
	add_child(shot_audio)
	tones.hit = _tone(1050,0.045,0.24)
	tones.tracking = _tone(780,0.025,0.15)
	tones.error = _tone(230,0.06,0.20)
	tones.shot = _tone(125,0.022,0.08)

func _tone(frequency: float, seconds: float, amplitude: float) -> AudioStreamWAV:
	var data = PackedByteArray()
	var count = int(22050*seconds)
	data.resize(count*2)
	for i in range(count):
		var t = float(i)/22050
		var envelope = sin(PI*float(i)/count)*exp(-3*float(i)/count)
		var sample = int(sin(TAU*frequency*t)*envelope*amplitude*32767)
		data.encode_s16(i*2,sample)
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = data
	return wav

func _play(kind: String) -> void:
	if profile.settings.volume <= 0:
		return
	var player = shot_audio if kind == "shot" else effect
	player.volume_db = linear_to_db(profile.settings.volume)
	player.stream = tones[kind]
	player.play()

func _smoke_test() -> void:
	# Runs the actual scene, with a separate profile, through each major UI/state.
	profile.file_path = "user://smoke-profile.json"
	profile.history = {}
	profile.settings.fullscreen = false
	for item in Catalog.TASKS:
		_start_task(item)
		await get_tree().process_frame
		_begin_countdown()
		_process(3.1)
		assert(state == "running")
		_pause()
		var before = session.elapsed
		_process(10)
		assert(session.elapsed == before)
		_continue_training()
		_process(3.1)
		_process(60.1)
		assert(state == "results")
		await get_tree().process_frame
	for n in [3,4,5,6]:
		_start_schulte(n)
		_begin_countdown()
		_process(3.1)
		_schulte_click(2)
		assert(session.errors == 1 and schulte_next == 1)
		_process(2.5)
		for number in range(1,n*n+1):
			_schulte_click(number)
		assert(state == "results")
		await get_tree().process_frame
	_show_settings("lobby")
	await get_tree().process_frame
	_close_settings()
	_show_history()
	await get_tree().process_frame
	_show_lobby()
	await get_tree().process_frame
	print("SMOKE_OK: %d 3D drills, 4 Schulte sizes, pause, settings, history, results" % Catalog.TASKS.size())
	get_tree().quit()

func _capture(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path("user://visual-qa/")
	DirAccess.make_dir_recursive_absolute(path)
	get_viewport().get_texture().get_image().save_png(path+name+".png")
	print("CAPTURE: "+name)
	if name in ["12-track_warmup","15-small-dark-training","16-large-dark-training"]:
		print("CROSS_SCALE "+str(cross._pixel_scale()))

func _visual_test() -> void:
	profile.file_path = "user://visual-profile.json"
	profile.settings = Profile.DEFAULTS.duplicate()
	profile.history = {}
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	get_window().size = Vector2i(1280,800)
	await _capture("01-lobby")
	_show_category(2)
	await _capture("02-micro")
	_show_settings("lobby")
	await _capture("03-settings")
	profile.settings.crosshair = 2
	_show_settings("lobby")
	cross_advanced.visible = true
	await _capture("03b-crosshair-detail")
	_start_task(Catalog.TASKS[0])
	await _capture("04-ready")
	_begin_countdown()
	_process(3.1)
	await _capture("05-training")
	# Exercise center-ray hit detection against the rendered sphere placement.
	var target = targets[0]
	camera.look_at(target.node.global_position)
	assert(_aimed_target() == target)
	_pause()
	await _capture("06-pause")
	_continue_training()
	_process(3.1)
	session.hits = 80
	session.shots = 90
	for value in [6800,7400,7200]:
		profile.record(_history_key(),{"score":value,"completed":true},false)
	_process(60.1)
	await _capture("07-results")
	_start_schulte(6)
	_begin_countdown()
	_process(3.1)
	await _capture("08-schulte")
	_schulte_click(1)
	assert(schulte_grid.get_children().all(func(b): return b.text == str(schulte_numbers[b.get_index()])))
	for number in range(2,37):
		_schulte_click(number)
	await _capture("09-schulte-results")
	for id in ["track_warmup","six","peek","switch"]:
		var selected = Catalog.TASKS.filter(func(item): return item.id == id)[0]
		_start_task(selected)
		_begin_countdown()
		_process(3.1)
		state = "capture"
		if id == "track_warmup":
			world.targets[0].hp = 0.7
			world.feedback(world.targets[0],true,true)
		if id == "peek":
			world.targets[0].node.position.x = 1.2
		await _capture("12-"+id)
	_show_lobby()
	get_window().size = Vector2i(960,640)
	await _capture("10-small-lobby")
	_show_settings("lobby")
	await _capture("11-small-settings")
	profile.settings.wall = 1
	_start_task(Catalog.TASKS.filter(func(item): return item.id == "track_warmup")[0])
	_begin_countdown()
	_process(3.1)
	state = "capture"
	await _capture("15-small-dark-training")
	get_window().size = Vector2i(1920,1080)
	await _capture("16-large-dark-training")
	_show_history()
	await _capture("17-history")
	print("VISUAL_OK")
	get_tree().quit()

func _benchmark_test() -> void:
	profile.settings = Profile.DEFAULTS.duplicate()
	profile.settings.volume = 0
	_start_task(Catalog.TASKS.filter(func(item): return item.id == "switch")[0])
	state = "running"
	session.active = true
	_build_training_ui()
	await get_tree().create_timer(1.0).timeout
	var timings: Array = []
	var started = Time.get_ticks_usec()
	var previous = started
	while Time.get_ticks_usec()-started < 5000000:
		await get_tree().process_frame
		var now = Time.get_ticks_usec()
		timings.append((now-previous)/1000.0)
		previous = now
	timings.sort()
	print("BENCHMARK "+JSON.stringify({"fps":Engine.get_frames_per_second(),
		"frame_limit":Engine.max_fps,
		"frame_ms_median":timings[timings.size()/2],"frame_ms_p95":timings[int(timings.size()*0.95)],
		"frame_ms_p99":timings[int(timings.size()*0.99)],"frame_ms_max":timings[-1],
		"engine_static_memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
		"engine_render_memory_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"adapter":RenderingServer.get_video_adapter_name()}))
	get_tree().quit()
