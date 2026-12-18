extends Control
## Local controls are sampled by the simulation. Only the sampled packet travels
## over the network. Camera motion, mode, captions and fingers stay local.

signal paused
signal camera_drag(delta: Vector2)

enum Device { TOUCH, KEYS, PAD }

const Arrangement := preload("res://controls/arrangement.gd")
const Icons := preload("res://controls/icons.gd")
const NAVY := Color("#132640")
const INK := Color("#091934")
const CREAM := Color("#fff6dd")
const GOLD := Color("#ffce39")
const ORANGE := Color("#ef7626")
const TEAL := Color("#5ce3bf")
const DIM := Color("#aabbd0")
const TEXT := {
	"run":"Тичай", "crouch":"Клек", "jump":"Скок", "grab":"Хвани",
	"throw":"Хвърли", "special":"Умение", "interact":"Действие"
}
const COMMANDS := ["", "Ела тук!", "Чакай!", "Вдигни!", "Пусни!", "Завърти!",
	"Дръпни!", "Бутай!", "Гравитация", "Кашон", "Нов товар", "Нов герой"]
const KEYS := {
	KEY_W:"up", KEY_S:"down", KEY_A:"left", KEY_D:"right",
	KEY_UP:"up", KEY_DOWN:"down", KEY_LEFT:"left", KEY_RIGHT:"right",
	KEY_SHIFT:"run", KEY_CTRL:"crouch", KEY_C:"crouch", KEY_SPACE:"jump",
	KEY_E:"grab", KEY_F:"interact", KEY_Q:"special", KEY_R:"throw",
	KEY_TAB:"swap", KEY_ESCAPE:"pause", KEY_M:"commands",
	KEY_T:"raise", KEY_G:"lower", KEY_Z:"ccw", KEY_X:"cw"
}
const PAD := {
	JOY_BUTTON_A:"jump", JOY_BUTTON_B:"crouch", JOY_BUTTON_X:"grab",
	JOY_BUTTON_Y:"interact", JOY_BUTTON_RIGHT_SHOULDER:"special",
	JOY_BUTTON_LEFT_SHOULDER:"commands", JOY_BUTTON_START:"pause",
	JOY_BUTTON_BACK:"swap", JOY_BUTTON_LEFT_STICK:"run",
	JOY_BUTTON_DPAD_UP:"raise", JOY_BUTTON_DPAD_DOWN:"lower",
	JOY_BUTTON_DPAD_LEFT:"ccw", JOY_BUTTON_DPAD_RIGHT:"cw"
}
const PACKET := {
	"move":Vector2.ZERO, "run":false, "crouch":false, "turn":0.0, "lift":0.0,
	"grab":false, "jump":false, "special":false, "throw":false,
	"interact":false, "swap":false, "command":0
}

var _device := Device.KEYS
var _solo := false
var _free := false
var _lefty := false
var _size := 1.0
var _alpha := 0.86
var _sensitivity := 1.0
var _vibration := true
var _shift := 0.0
var _edge := 24.0
var _bottom := 0.0
var _data: Dictionary = {}
var _subtitle := ""
var _subtitle_time := 0.0
var _dirty := true
var _redraw_age := 0.0
var _icons := Icons.new()
var _styles := {}
var _layout_editor := Arrangement.new()

# Persistent controls and single-tick pulses have separate lifetimes.
var _pending := {}
var _pressed := {}
var _axes := {}
var _fingers := {}
var _circles := {} # name -> Vector3(center.x, center.y, radius)
var _stick := Vector2.ZERO
var _adjust := Vector2.ZERO
var _toggle := ""
var _menu: Array[int] = []
var _choice := 0

func setup(options: Dictionary, solo: bool, free: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_solo = solo
	_free = free
	_lefty = options.get("lefty", false)
	_size = clampf(options.get("size", 1.0), 0.75, 1.25)
	_alpha = clampf(options.get("opacity", 0.86), 0.35, 1.0)
	_sensitivity = clampf(options.get("sensitivity", 1.0), 0.3, 2.5)
	_vibration = options.get("vibration", true)
	_shift = clampf(options.get("shift", 0.0), -16, 96)
	_device = Device.TOUCH if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") else Device.KEYS
	if not resized.is_connected(_layout):
		resized.connect(_layout)
		visibility_changed.connect(_release)
		Input.joy_connection_changed.connect(_pad_changed)
	_release()
	_layout()

func refresh(data: Dictionary) -> void:
	var changed := bool(_data.get("held", false)) != bool(data.get("held", false))
	_data = data.duplicate()
	if changed:
		_adjust = Vector2.ZERO
		_layout()
	_dirty = true

func caption(text: String) -> void:
	_subtitle = text
	_subtitle_time = 3.0
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _layout_editor.hold_time > 0.0:
		_layout_editor.hold_time += delta
		_dirty = true
		if _layout_editor.hold_time >= 0.8:
			_release()
			_layout_editor.begin()
			_layout()
	if _subtitle_time > 0.0:
		_subtitle_time -= delta
		if _subtitle_time <= 0.0:
			_subtitle = ""
			_dirty = true
	var look := _analog(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if look != Vector2.ZERO and _menu.is_empty():
		camera_drag.emit(look * minf(delta, 0.05) * 650.0 * _sensitivity)
	_redraw_age += delta
	if _dirty and _redraw_age >= 1.0 / 30.0:
		queue_redraw()
		_dirty = false
		_redraw_age = 0.0

func _analog(x_axis: int, y_axis: int) -> Vector2:
	var raw := Vector2(_axes.get(x_axis, 0.0), _axes.get(y_axis, 0.0))
	return raw.normalized() * clampf((raw.length() - 0.18) / 0.82, 0.0, 1.0)

func _on(action: String) -> bool:
	return _pressed.has(action) or _toggle == action

func sample() -> Dictionary:
	var packet := PACKET.duplicate()
	if not is_visible_in_tree() or not _menu.is_empty() or _layout_editor.editing:
		return packet
	packet.merge(_pending, true)
	_pending.clear()
	var keys := Vector2(int(_on("right")) - int(_on("left")), int(_on("down")) - int(_on("up")))
	packet.move = (keys + _stick + _analog(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)).limit_length()
	packet.crouch = _on("crouch")
	packet.run = not packet.crouch and (_on("run") or _axes.get(JOY_AXIS_TRIGGER_LEFT, 0.0) > 0.45)
	packet.turn = clampf(_adjust.x + int(_on("cw")) - int(_on("ccw")), -1.0, 1.0)
	packet.lift = clampf(-_adjust.y + int(_on("raise")) - int(_on("lower")), -1.0, 1.0)
	return packet

func _release() -> void:
	if _layout_editor.editing:
		_layout_editor.cancel()
		_layout()
	_layout_editor.hold_time = 0.0
	_fingers.clear()
	_axes.clear()
	_pressed.clear()
	_pending.clear()
	_stick = Vector2.ZERO
	_adjust = Vector2.ZERO
	_toggle = ""
	_menu.clear()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release()

func _pad_changed(_id: int, connected: bool) -> void:
	if not connected:
		_release()

func _switch(to: Device) -> void:
	if _device != to:
		_device = to
		_toggle = ""
		_layout()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if _layout_editor.editing:
		if event is InputEventScreenTouch:
			_edit_touch(event.index, event.position, event.pressed and not event.canceled)
		elif event is InputEventScreenDrag:
			_edit_move(event.index, event.position)
		elif event is InputEventKey and event.keycode == KEY_ESCAPE:
			_release()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			_layout_editor.hold_time = 0.0
		_switch(Device.TOUCH)
		_pointer(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and _fingers.has(-1):
		_drag(-1, event.position, event.relative)
	elif event is InputEventKey and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		_switch(Device.KEYS)
		if key >= KEY_0 and key <= KEY_9 or key == KEY_MINUS:
			if event.pressed:
				_command(11 if key == KEY_MINUS else (10 if key == KEY_0 else key - KEY_0))
		elif key == KEY_ENTER and not _menu.is_empty():
			if event.pressed:
				_command(_menu[_choice])
		elif KEYS.has(key):
			_button(KEYS[key], event.pressed)
		else:
			return
	elif event is InputEventJoypadButton and PAD.has(event.button_index):
		_switch(Device.PAD)
		_button(PAD[event.button_index], event.pressed)
	elif event is InputEventJoypadMotion:
		var prior: float = _axes.get(event.axis, 0.0)
		_axes[event.axis] = event.axis_value
		if absf(event.axis_value) > 0.25:
			_switch(Device.PAD)
		if event.axis == JOY_AXIS_TRIGGER_RIGHT and prior < 0.55 and event.axis_value >= 0.55:
			_button("throw", true)
	else:
		return
	get_viewport().set_input_as_handled()

func _button(action: String, down: bool) -> void:
	if not down:
		_pressed.erase(action)
		return
	if not _menu.is_empty():
		match action:
			"cw", "right": _choice += 1
			"ccw", "left": _choice -= 1
			"lower", "down": _choice += 2
			"raise", "up": _choice -= 2
			"jump", "grab":
				_command(_menu[_choice])
				return
			"pause", "crouch", "commands":
				_menu.clear()
				queue_redraw()
				return
		_choice = posmod(_choice, _menu.size())
		queue_redraw()
		return
	match action:
		"pause":
			_release()
			paused.emit()
		"commands":
			_release()
			if _solo:
				_menu.assign(range(1, 8))
			if _free:
				_menu.append_array([8, 9, 10, 11])
			_choice = 0
		"swap":
			if _solo:
				_pending.swap = true
		"grab", "special", "jump", "throw", "interact":
			_pending[action] = true
		_: _pressed[action] = true
	queue_redraw()

func _command(index: int) -> void:
	if (index >= 1 and index <= 7 and _solo) or (index >= 8 and index <= 11 and _free):
		_pending.command = index
		_menu.clear()
		queue_redraw()

func _layout() -> void:
	_edge = 24.0
	_bottom = 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		if safe.has_area() and screen.x > 0 and screen.y > 0:
			_edge = maxf(_edge, maxf(safe.position.x, screen.x - safe.end.x) * size.x / screen.x + 8.0)
			_bottom = maxf(0.0, (screen.y - safe.end.y) * size.y / screen.y - 12.0)
	_circles.clear()
	var right := size.x - _edge - 34.0
	_circles.pause = Vector3(right, 56, 34)
	if _solo or _free:
		_circles.commands = Vector3(right - 84, 56, 34)
	if _solo:
		_circles.swap = Vector3(right - 168, 56, 34)
	if _device == Device.TOUCH:
		_place("stick", false, 120, 139, 102)
		_place("run", false, 96, 301, 44)
		_place("crouch", false, 276, 77, 45)
		_place("grab", true, 94, 108, 69)
		_place("jump", true, 46, 236, 48)
		_place("interact", true, 234, 79, 48)
		_place("special", true, 242, 205, 50)
		if _layout_editor.editing or _data.get("held", false):
			_place("throw", true, 137, 304, 48)
			_place("adjust", false, 277, 261, 78)
		if _layout_editor.editing:
			_layout_editor.check(_circles)
	queue_redraw()

func _edit_touch(id: int, pos: Vector2, down: bool) -> void:
	if not down:
		_fingers.erase(id)
		return
	if pos.y < 140:
		_layout_editor.select(pos, size.x)
		_fingers.clear()
		_layout()
		return
	var distance := INF
	for key in _circles:
		var c: Vector3 = _circles[key]
		var d := pos.distance_to(Vector2(c.x, c.y))
		if d < c.z and d < distance:
			distance = d
			_fingers[id] = key

func _edit_move(id: int, pos: Vector2) -> void:
	if _fingers.has(id):
		var key: String = _fingers[id]
		var c: Vector3 = _circles[key]
		var bounds := _touch_area().grow(-c.z)
		var target := pos.clamp(bounds.position,bounds.end)
		_layout_editor.move(key, target-Vector2(c.x,c.y), _lefty)
		_layout()

func _touch_area() -> Rect2:
	return Rect2(_edge, 145, size.x - 2*_edge, size.y - 157 - _bottom)

func _place(key: String, at_right: bool, x: float, y: float, radius: float) -> void:
	var px := _edge + x * _size
	if at_right != _lefty:
		px = size.x - px
	var origin := Vector2(px, size.y - y * _size - _shift - _bottom)
	_circles[key] = _layout_editor.place(key, origin, radius * _size, _lefty, _touch_area())

func _pointer(id: int, pos: Vector2, down: bool) -> void:
	if not down:
		match _fingers.get(id, ""):
			"pause":
				if _layout_editor.hold_time > 0.0:
					_button("pause",true)
					return
			"stick": _stick = Vector2.ZERO
			"adjust": _adjust = Vector2.ZERO
		_fingers.erase(id)
		queue_redraw()
		return
	if not _menu.is_empty():
		for i in _menu.size():
			if _option_rect(i).has_point(pos):
				_command(_menu[i])
				return
		_menu.clear()
		queue_redraw()
		return
	var pick := "camera"
	var best := 1.05
	for id_key in _circles:
		var c: Vector3 = _circles[id_key]
		var distance := pos.distance_to(Vector2(c.x, c.y)) / c.z
		if distance < best:
			best = distance
			pick = id_key
	if pick != "camera" and _fingers.values().has(pick):
		return
	_fingers[id] = pick
	if _vibration and id >= 0 and pick not in ["stick", "camera", "adjust"]:
		Input.vibrate_handheld(18)
	match pick:
		"pause":
			if id >= 0:
				_layout_editor.hold_time = 0.001
			else:
				_button("pause", true)
		"camera": return
		"stick", "adjust": _drag(id, pos, Vector2.ZERO)
		"run", "crouch": _toggle = "" if _toggle == pick else pick
		_: _button(pick, true)
	queue_redraw()

func _drag(id: int, pos: Vector2, relative: Vector2) -> void:
	var pick: String = _fingers.get(id, "")
	if pick == "camera":
		camera_drag.emit(relative * _sensitivity)
	elif pick in ["stick", "adjust"] and _circles.has(pick):
		var c: Vector3 = _circles[pick]
		var offset := (pos - Vector2(c.x, c.y)) / c.z
		if pick == "stick":
			_stick = offset.normalized() * clampf((offset.length() - 0.08) / 0.65, 0.0, 1.0)
		else:
			_adjust = offset.normalized() * clampf((offset.length() - 0.2) / 0.45, 0.0, 1.0)
			if absf(_adjust.x) < 0.32:
				_adjust.x = 0.0
			if absf(_adjust.y) < 0.32:
				_adjust.y = 0.0
		queue_redraw()

# A small style cache keeps the overlay independent of the scene theme.
func _panel(rect: Rect2, color: Color, radius: int = 18, raised: bool = false) -> void:
	var key := Vector3i(color.to_rgba32(), radius, int(raised))
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		if raised:
			style.shadow_size = 3
			style.shadow_offset = Vector2(0, 3)
			style.shadow_color = Color(INK, 0.41)
			style.set_border_width_all(2)
			style.border_color = Color(CREAM, 0.21)
		_styles[key] = style
	draw_style_box(_styles[key], rect)

func _text(s: String, center: Vector2, height: int, color: Color, width: float, left := false) -> void:
	var font := get_theme_default_font()
	var line := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, height)
	if line.x > width:
		height = maxi(12, floori(height * width / line.x))
		line = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, height)
	var p := center + Vector2(0 if left else -line.x * 0.5, font.get_ascent(height) - line.y * 0.5)
	draw_string(font, p.round(), s, HORIZONTAL_ALIGNMENT_LEFT, width, height, color)

func _bar(rect: Rect2, amount: float, color: Color) -> void:
	_panel(rect, INK, 4)
	rect.size.x *= clampf(0.01 * amount, 0.0, 1.0)
	if rect.size.x >= 1.0:
		_panel(rect, color, 4)

func _header() -> void:
	var x := _edge
	var mid := size.x * 0.5
	var hp := clampi(roundi(_data.get("health", 100.0)), 0, 100)
	var health_color := TEAL if hp > 60 else (GOLD if hp > 25 else Color("#ff7b5c"))
	_panel(Rect2(x, 20, 356, 92), Color(NAVY, 0.95), 20, true)
	_icons.draw(self, "box", Vector2(x+35, 65), 42, GOLD)
	_text(str(_data.get("level", "")).to_upper(), Vector2(x+69, 41), 15, GOLD, 269, true)
	_text(_data.get("item", ""), Vector2(x+69, 67), 22, CREAM, 208, true)
	_text("%d%%" % hp, Vector2(x+313, 67), 18, health_color, 52)
	_bar(Rect2(x+69, 90, 267, 8), hp, health_color)
	var seconds := maxi(0, int(_data.get("time", 0)))
	var distance := maxi(0, ceili(_data.get("distance", 0.0)))
	var ping: int = _data.get("ping", -1)
	if _free:
		_panel(Rect2(mid-101, 20, 202, 56), Color(NAVY, 0.93), 28, true)
		_text("Свободна игра", Vector2(mid,48), 20, CREAM, 178)
	else:
		_panel(Rect2(mid-137, 20, 274, 56), Color(NAVY, 0.93), 28, true)
		_icons.draw(self, "clock", Vector2(mid-107, 48), 26, CREAM)
		_text("%02d:%02d" % [floori(seconds / 60.0), seconds % 60], Vector2(mid-48,48), 24, CREAM, 82)
		draw_line(Vector2(mid+7,34), Vector2(mid+7,62), Color(DIM,0.42), 2)
		_icons.draw(self, "arrow", Vector2(mid+36, 48), 27, GOLD, _data.get("heading", 0.0))
		_text("%d м" % distance, Vector2(mid+86,48), 23, GOLD, 66)
	if ping >= 0:
		_panel(Rect2(size.x-_edge-183, 28, 99, 49), Color(NAVY, 0.9), 20)
		_text("%d мс" % ping, Vector2(size.x-_edge-134,52), 18, TEAL if ping <= 120 else GOLD, 80)
	var hint: String = _data.get("hint", "")
	if not hint.is_empty():
		var length := clampf(get_theme_default_font().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 44, 104.0, size.x-2.0*_edge-720.0)
		_panel(Rect2(mid-length*0.5, 90, length, 45), Color(INK,0.87), 20)
		_text(hint, Vector2(mid,112), 21, GOLD, length-28)

func _disc(p: Vector2, radius: float, base: Color, rim: Color, alpha: float) -> void:
	draw_circle(p + Vector2(0,4), radius+1, Color(INK, 0.44 * alpha), true, -1.0, true)
	draw_circle(p, radius, Color(base, alpha), true, -1.0, true)
	draw_circle(p, radius-1.6, Color(rim, alpha), false, 3.2, true)

func _draw_button(key: String, c: Vector3, down: bool) -> void:
	var p := Vector2(c.x, c.y + (3 if down else 0))
	var radius := c.z
	var is_top := key in ["commands", "swap", "pause"]
	if is_top:
		_disc(p, radius, GOLD if down else NAVY, CREAM if down else Color("#55708c"), 0.95)
		_icons.draw(self, key, p, 32, NAVY if down else CREAM)
		if key == "pause" and _layout_editor.hold_time > 0:
			draw_arc(p, radius+4, -PI/2, -PI/2+TAU*_layout_editor.hold_time/0.8, 36, GOLD, 5, true)
		return
	var bright := key == "grab" or down or key == _toggle
	var base := (ORANGE if down else GOLD) if bright else NAVY
	var tone := NAVY if bright else CREAM
	var alpha := maxf(_alpha, 0.74) if bright else _alpha
	var cooldown: float = _data.get("cooldown", 0.0)
	_disc(p, radius, base, GOLD if bright or key == "special" else DIM, alpha)
	if key == "special" and cooldown > 0.0 and not _layout_editor.editing:
		_text("%d с" % ceili(cooldown), p, roundi(25*_size), CREAM, radius*1.72)
		return
	var label: String = "Пусни" if key == "grab" and _data.get("held", false) else TEXT[key]
	if key == "interact" and _data.get("held", false):
		label = "Захват"
	var ink := Color(tone, maxf(0.75, _alpha))
	_icons.draw(self, key, p-Vector2(0,radius*0.18), radius*0.85, ink)
	_text(label, p+Vector2(0,radius*0.45), roundi(radius*0.35), ink, radius * 1.38)

func _draw_pad(key: String, c: Vector3) -> void:
	var p := Vector2(c.x,c.y)
	var radius := c.z
	var adjust := key == "adjust"
	var axis := _adjust if adjust else _stick
	var color := Color(CREAM, _alpha)
	draw_circle(p, radius, Color(INK, _alpha*0.56), true, -1.0, true)
	draw_circle(p, radius-1.5, Color(CREAM, _alpha*0.63), false, 3, true)
	for i in 4:
		var angle := PI * 0.5 * i
		var point := p + Vector2.UP.rotated(angle) * radius * 0.72
		var turn := adjust and i % 2 == 1
		_icons.draw(self, "turn" if turn else "chevron", point, (25 if turn else 31)*_size, color, angle - (PI*0.5 if turn else 0.0))
	var thumb := p + axis*radius*0.58
	var active := axis != Vector2.ZERO
	_disc(thumb, radius * (0.32 if adjust else 0.41), GOLD if active else NAVY, CREAM, _alpha)
	if adjust:
		_icons.draw(self, "box", thumb, 27*_size, NAVY if active else GOLD)
	else:
		draw_circle(thumb, 8*_size, CREAM if not active else INK, true, -1.0, true)

func _pilot() -> void:
	var touch := _device == Device.TOUCH
	var cx := size.x*0.5
	var px := cx-124 if touch else _edge
	var py := size.y-88-_bottom
	_panel(Rect2(px,py,248,66), Color(NAVY,0.94), 19, true)
	_icons.draw(self, "special", Vector2(px+26,py+32), 30, GOLD)
	_text(_data.get("hero", ""), Vector2(px+51,py+24), 19, CREAM, 180, true)
	var stamina: float = _data.get("stamina", 100.0)
	_bar(Rect2(px+51,py+44,178,7), stamina, GOLD if stamina > 25.0 else ORANGE)
	if not touch:
		_desktop_hints(py)
	if _subtitle.is_empty():
		return
	var width := minf(820, size.x - 2 * _edge - 2 * (362 * _size if touch else 48.0))
	var cy := py-48
	var font := get_theme_default_font()
	var font_size := 21
	var lines := PackedStringArray([""])
	for word in _subtitle.split(" ", false):
		var joined := (lines[-1]+" "+word).strip_edges()
		if font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width-44:
			lines[-1] = joined
		else:
			lines.append(word)
	var height := lines.size()*28+18
	var y := cy - height + 24
	_panel(Rect2(cx-width/2, y, width, height), Color(INK, 0.93), 18)
	for i in lines.size():
		_text(lines[i], Vector2(cx, y+23+i*28), font_size, CREAM, width-34)

func _desktop_hints(py: float) -> void:
	var pad := _device == Device.PAD
	var held: bool = _data.get("held", false)
	var cd: float = _data.get("cooldown", 0.0)
	var pairs := [
		["X" if pad else "E", "Пусни" if held else "Хвани"],
		["A" if pad else "Space", "Скок"],
		["RB" if pad else "Q", "Умение" if cd <= 0 else "%d с" % ceili(cd)]
	]
	if held:
		pairs.append_array([["↑ ↓" if pad else "T G","Височина"],["← →" if pad else "Z X","Завърти"],["RT" if pad else "R","Хвърли"]])
	else:
		pairs.append_array([["Y" if pad else "F","Действие"],["LT" if pad else "Shift","Тичай"]])
		if _solo or _free:
			pairs.append(["LB" if pad else "M","Команди"])
	var width := minf(size.x - _edge*2 - 280, 150.0 * pairs.size())
	var step := width / pairs.size()
	var x := size.x-_edge-width
	_panel(Rect2(x, py+6, width, 54), Color(NAVY,0.91), 17, true)
	for pair in pairs:
		var w := 29.0 if pair[0].length() == 1 else 51.0
		_panel(Rect2(x+10, py+18, w, 30), CREAM, 7)
		_text(pair[0], Vector2(x+10+w*0.5, py+33), 16, NAVY, w-4)
		_text(pair[1], Vector2(x+w+18,py+33), 17, CREAM, step-w-22, true)
		x += step

func _menu_rect() -> Rect2:
	var h := 94 + ceili(_menu.size()*0.5)*75
	return Rect2(size.x*0.5-294, (size.y-h)*0.5, 588, h)

func _option_rect(i: int) -> Rect2:
	return Rect2(_menu_rect().position + Vector2(20+i%2*279,76+floori(i*0.5)*75), Vector2(269,65))

func _draw_menu() -> void:
	var bounds := _menu_rect()
	draw_rect(Rect2(Vector2.ZERO,size), Color(INK, 0.5))
	_panel(bounds, NAVY, 26, true)
	_text("КОМАНДИ", bounds.position+Vector2(30,38), 26, CREAM, 300, true)
	_icons.draw(self, "close", bounds.position+Vector2(543,38), 33, CREAM)
	for i in _menu.size():
		var rect := _option_rect(i)
		var selected := _choice == i and _device != Device.TOUCH
		var idx := _menu[i]
		var accent := GOLD if idx < 8 else TEAL
		_panel(rect, accent if selected else INK, 14)
		var shortcut := str(idx) if idx < 10 else ("0" if idx == 10 else "-")
		if _device == Device.KEYS:
			_text(shortcut, rect.position+Vector2(24,33), 17, NAVY if selected else accent, 20)
		_text(COMMANDS[idx], rect.get_center(), 22, NAVY if selected else CREAM, 195)

func _draw_editor() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color(INK, 0.86))
	_text(_layout_editor.title(), Vector2(size.x/2, 32), 23, ORANGE if _layout_editor.conflict else CREAM, 800)
	for i in Arrangement.ACTIONS.size():
		var rect := _layout_editor.rect(i,size.x)
		var fill := NAVY if i < 2 else (DIM if _layout_editor.conflict else GOLD)
		_panel(rect, fill, 16, true)
		_text(Arrangement.ACTIONS[i], rect.get_center(), 19, NAVY if i == 2 else CREAM, 194)

func _draw() -> void:
	if _data.is_empty():
		return
	if _layout_editor.editing:
		_draw_editor()
	else:
		_header()
		_pilot()
	var pressed := _fingers.values()
	for k in _circles:
		if _layout_editor.editing and k in ["pause", "commands", "swap"]:
			continue
		if k in ["stick","adjust"]:
			_draw_pad(k, _circles[k])
		else:
			_draw_button(k, _circles[k], k in pressed)
	if not _menu.is_empty():
		_draw_menu()
