extends Control
var values: Array = []
var font: Font

func _draw() -> void:
	if values.is_empty() or font == null:
		return
	var area = Rect2(38, 30, size.x - 76, size.y - 65)
	var lo = float(values.min())
	var hi = float(values.max())
	var span = maxf(hi - lo, 100.0)
	lo = maxf(0.0, lo - span * 0.15)
	hi += span * 0.15
	for i in range(4):
		var y = area.position.y + i * area.size.y / 3.0
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color("e8edf0"), 1)
	var points = PackedVector2Array()
	for i in range(values.size()):
		var x = area.get_center().x if values.size() == 1 else area.position.x + float(i) / (values.size()-1) * area.size.x
		var y = area.end.y - (float(values[i]) - lo) / maxf(hi-lo, 1) * area.size.y
		points.append(Vector2(x,y))
	if points.size() > 1:
		draw_polyline(points, Color("18afc5"), 3, true)
	for i in range(points.size()):
		draw_circle(points[i], 5, Color("18afc5"))
		draw_string(font, points[i]+Vector2(-18,-12), "%.0f" % values[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("27313a"))
		draw_string(font, Vector2(points[i].x-20,area.end.y+25), "本次" if i == points.size()-1 else "第%d次" % (i+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("7b8790"))

