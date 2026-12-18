extends RefCounted
## The editor stores logical offsets, not screen coordinates. A layout survives
## changes to handedness, DPI, display ratio and the global vertical offset.
const FILE := "user://touch.cfg"
const ACTIONS := ["Отказ","По подразбиране","Запази"]
var editing := false
var hold_time := 0.0
var conflict := false
var error := false
var _offsets := {}
var _draft := {}

func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var saved = cfg.get_value("touch","layout",{})
		if saved is Dictionary:
			for key in saved:
				if saved[key] is Vector2 and saved[key].is_finite():
					_offsets[key] = saved[key]

func begin() -> void:
	editing = true
	conflict = false
	error = false
	_draft = _offsets.duplicate()

func cancel() -> void:
	editing = false
	hold_time = 0.0
	_draft.clear()

func place(key: String, origin: Vector2, radius: float, lefty: bool, area: Rect2) -> Vector3:
	var d: Vector2 = (_draft if editing else _offsets).get(key, Vector2.ZERO)
	if lefty:
		d.x = -d.x
	var bounds := area.grow(-radius)
	var p := (origin + d).clamp(bounds.position, bounds.end)
	return Vector3(p.x, p.y, radius)

func move(key: String, displacement: Vector2, lefty: bool) -> void:
	if lefty:
		displacement.x = -displacement.x
	_draft[key] = _draft.get(key,Vector2.ZERO) + displacement

func check(circles: Dictionary) -> void:
	conflict = false
	var actions := circles.keys()
	for i in actions.size():
		var a: Vector3 = circles[actions[i]]
		for j in range(i):
			var b: Vector3 = circles[actions[j]]
			if Vector2(a.x-b.x,a.y-b.y).length() < a.z+b.z+2.0:
				conflict = true
				return

func rect(i: int, width: float) -> Rect2:
	return Rect2(0.5*width-322+218*i, 65, 208, 63)

func select(pos: Vector2, width: float) -> void:
	if rect(0,width).has_point(pos):
		cancel()
	elif rect(1,width).has_point(pos):
		_draft.clear()
	elif rect(2,width).has_point(pos) and not conflict:
		var cfg := ConfigFile.new()
		cfg.set_value("touch","layout",_draft)
		error = cfg.save(FILE) != OK
		if not error:
			_offsets = _draft.duplicate()
			cancel()

func title() -> String:
	if conflict:
		return "Бутоните се застъпват. Раздалечи ги."
	if error:
		return "Неуспешен запис. Опитай пак."
	return "Премести бутоните с пръст"
