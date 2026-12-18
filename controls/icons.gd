extends RefCounted
## Matching hand-drawn, round-ended pictograms on a 32 × 32 design grid.

var _canvas: CanvasItem
var _ink: Color

func _stroke(coords: Array, width: float = 3.0) -> void:
	var p := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		p.append(Vector2(coords[i], coords[i + 1]))
	_canvas.draw_polyline(p, _ink, width, true)
	for point in [p[0], p[p.size() - 1]]:
		_canvas.draw_circle(point, width * 0.5, _ink, true, -1.0, true)

func _fill(coords: Array) -> void:
	var p := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		p.append(Vector2(coords[i], coords[i + 1]))
	_canvas.draw_colored_polygon(p, _ink)

func draw(canvas: CanvasItem, name: String, center: Vector2, width: float, color: Color, angle := 0.0) -> void:
	_canvas = canvas
	_ink = color
	canvas.draw_set_transform(center, angle, Vector2.ONE * (width / 32.0))
	match name:
		"pause":
			_stroke([-6,-10,-6,10], 6)
			_stroke([6,-10,6,10], 6)
		"swap":
			_stroke([-13,-6,12,-6,6,-12])
			_stroke([13,6,-12,6,-6,12])
		"commands":
			_stroke([-12,-10,12,-10,14,-8,14,6,12,8,-2,8,-8,13,-8,8,-12,8,-14,6,-14,-8,-12,-10], 2.5)
			for x in [-7,0,7]:
				canvas.draw_circle(Vector2(x,-1), 2.0, _ink, true, -1.0, true)
		"clock":
			canvas.draw_circle(Vector2(0,2), 11.5, _ink, false, 3, true)
			_stroke([0,2,5,-3])
			_stroke([-3,-14,3,-14])
			_stroke([10,-7,12,-9])
		"arrow":
			_fill([0,-15,13,13,0,7,-13,13])
		"box":
			_stroke([-13,-7,0,-13,13,-7,13,7,0,14,-13,7,-13,-7,0,0,13,-7], 2.4)
			_stroke([0,0,0,14], 2.4)
			_stroke([-7,-10,6,-4,6,1], 2.8)
		"grab":
			_stroke([-5,13,-14,-1,-13,-4,-10,-4,-6,0,-7,-9,-5,-11,-3,-10,-2,-3,-2,-13,0,-14,2,-13,2,-3,3,-10,5,-11,7,-10,6,-2,8,-7,10,-8,12,-6,11,5,7,13,-5,13], 2.2)
		"throw":
			_stroke([-13,6,-5,10,7,10,13,5])
			_stroke([-13,0,-4,2,0,2])
			_stroke([-8,-5,-1,-12,6,-5], 3.6)
			_stroke([-1,-11,-1,-3])
		"jump":
			_stroke([-11,11,11,11])
			_stroke([0,3,0,-12])
			_stroke([-9,-3,0,-12,9,-3])
		"run":
			canvas.draw_circle(Vector2(6,-11), 3.7, _ink, true, -1.0, true)
			_stroke([-4,2,2,-5], 5)
			_stroke([-13,-2,-7,-6,2,-5,8,1,14,-2])
			_stroke([-14,12,-7,10,-3,2,5,5,7,13], 3.5)
		"crouch":
			canvas.draw_circle(Vector2(5,-9), 4, _ink, true, -1.0, true)
			_stroke([1,-3,-8,3,-3,6], 5)
			_stroke([-8,3,3,3,-6,12,1,12], 3.5)
			_stroke([0,-2,8,0,13,7])
		"interact":
			canvas.draw_arc(Vector2.ZERO, 12, 0, TAU, 32, _ink, 3.0, true)
			_stroke([0,-6,0,1], 3.8)
			canvas.draw_circle(Vector2(0,6), 2.0, _ink, true, -1.0, true)
		"special":
			_fill([-1,-14,10,-14,3,-3,12,-3,-6,15,-3,4,-12,4])
		"chevron":
			_stroke([-8,3,0,-4,8,3], 3.8)
		"turn":
			canvas.draw_arc(Vector2(-1,1), 10, -2.0, 1.65, 26, _ink, 3.2, true)
			_stroke([1,5,-4,10,1,15])
		"close":
			_stroke([-8,-8,8,8])
			_stroke([-8,8,8,-8])
	canvas.draw_set_transform(Vector2.ZERO)
	_canvas = null
