extends Control

var glyph := ""
var ink := Color.WHITE


func _draw() -> void:
	draw_set_transform((size - Vector2(22, 22)) / 2.0)
	match glyph:
		"home":
			_line([2,10,11,3,20,10,18,10,18,19,13,19,13,14,9,14,9,19,4,19,4,10,2,10])
		"book":
			_line([11,6,7,4,2,5,2,17,7,16,11,18,15,16,20,17,20,5,15,4,11,6,11,18])
		"cards":
			_line([4,7,16,7,16,19,4,19,4,7])
			_line([8,4,19,4,19,15])
		"game":
			_line([6,7,16,7,19,10,21,17,18,19,14,15,8,15,4,19,1,17,3,10,6,7])
			_line([5,11,9,11])
			_line([7,9,7,13])
			draw_circle(Vector2(15, 11), 1.2, ink)
			draw_circle(Vector2(17, 13), 1.2, ink)
		"chart":
			_line([3,3,3,19,20,19])
			_line([7,15,7,11])
			_line([12,15,12,8])
			_line([17,15,17,5])
		"sound":
			_line([2,8,6,8,11,4,11,18,6,14,2,14,2,8])
			draw_arc(Vector2(10,11), 5, -0.75, 0.75, 12, ink, 1.65, true)
			draw_arc(Vector2(10,11), 9, -0.75, 0.75, 14, ink, 1.65, true)
		"headphones":
			draw_arc(Vector2(11,11), 8, PI, TAU, 20, ink, 1.65, true)
			_line([3,11,3,17,7,17,7,11,3,11])
			_line([19,11,19,17,15,17,15,11,19,11])
		"arrow":
			_line([4,11,18,11,13,6])
			_line([18,11,13,16])
		"sun":
			draw_arc(Vector2(11, 11), 4, 0, TAU, 28, ink, 1.65, true)
			for i in range(8):
				var direction := Vector2.from_angle(i * TAU / 8.0)
				draw_line(Vector2(11,11) + direction * 7, Vector2(11,11) + direction * 9, ink, 1.5, true)
		"moon":
			_line([14,18,9,19,5,17,3,13,3,10,5,6,10,3,9,8,11,12,15,14,19,13,17,17,14,18])
		"check":
			_line([4,11,9,16,18,6])
		"more":
			for x in [5, 11, 17]:
				draw_circle(Vector2(x,11), 1.45, ink)
		"add":
			_line([4,11,18,11])
			_line([11,4,11,18])
		"repeat":
			_line([4,10,4,6,17,6,14,3])
			_line([17,6,14,9])
			_line([18,12,18,16,5,16,8,19])
			_line([5,16,8,13])
		"target":
			draw_arc(Vector2(11,11), 8, 0, TAU, 28, ink, 1.65, true)
			draw_arc(Vector2(11,11), 4, 0, TAU, 20, ink, 1.65, true)
			draw_circle(Vector2(11,11), 1.2, ink)


func _line(coordinates: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, coordinates.size(), 2):
		points.append(Vector2(coordinates[i], coordinates[i + 1]))
	draw_polyline(points, ink, 1.65, true)
