extends Control
var kind = 0
var color = Color.WHITE
var length_px = 3.0
var thickness_px = 1.0
var gap_px = 2.0
var horizontal_ratio = 1.0
var last_screen_scale = -1.0

func _process(_delta: float) -> void:
	var scale_now = _pixel_scale()
	if not is_equal_approx(scale_now,last_screen_scale):
		last_screen_scale = scale_now
		queue_redraw()

func _pixel_scale() -> float:
	return (get_viewport().get_final_transform()*get_global_transform_with_canvas()).get_scale().abs().x

func configure(settings: Dictionary) -> void:
	kind = int(settings.crosshair)
	color = [Color.WHITE,Color("ee344d"),Color("29c3d7")][int(settings.crosscolor)]
	length_px = float(settings.cross_size)
	thickness_px = float(settings.cross_width)
	gap_px = float(settings.cross_gap)
	horizontal_ratio = float(settings.cross_wide)
	queue_redraw()

func _draw() -> void:
	# Use physical pixels so window/fullscreen stretching does not inflate it.
	var px = 1.0 / maxf(_pixel_scale(),0.01)
	var c = size * 0.5
	var outline = Color(0.04,0.06,0.08,0.85)
	if kind == 0:
		var radius = length_px * 0.5 * px
		draw_circle(c,radius+0.65*px,outline,true,-1,true)
		draw_circle(c,radius,color,true,-1,true)
	else:
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var gap = gap_px if kind == 2 else 0.0
			var extent = length_px * (horizontal_ratio if d.x != 0 else 1.0)
			var a = c+d*gap*px
			var b = c+d*(gap+extent)*px
			draw_line(a,b,outline,(thickness_px+1.2)*px,true)
			draw_line(a,b,color,thickness_px*px,true)
