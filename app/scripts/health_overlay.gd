extends Control
var arena
var font: Font

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(arena) or not arena.show_health:
		return
	for t in arena.targets:
		if not t.node.visible:
			continue
		var anchor = t.node.global_position + Vector3(0,t.radius+0.26,0)
		if arena.camera.is_position_behind(anchor):
			continue
		var p = arena.camera.unproject_position(anchor)
		var rect = Rect2(p-Vector2(29,8),Vector2(58,5))
		draw_rect(rect.grow(1),Color(0.06,0.1,0.12,0.55))
		draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(t.hp/t.max_hp,0,1),rect.size.y)),Color("4bd67b"))
		if font != null:
			var ink = Color("28563c") if arena.env.background_color.get_luminance() > 0.5 else Color("d4ffe1")
			draw_string(font,p+Vector2(-19,-13),"%.1f 秒"%maxf(t.hp,0),HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
