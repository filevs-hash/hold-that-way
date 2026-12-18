extends SceneTree
## HOME=/workspace/scratch/hud godot --headless --path . --script res://controls/test_hud.gd
## Run under a real display with -- --shots=<directory> for review images.
const Controls := preload("res://controls/hud.gd")
var hud := Controls.new()
var checks := 0
var failures := 0
var pauses := 0
var camera := Vector2.ZERO
var shots := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _key(k: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.pressed = down
	root.push_input(event, true)

func _finger(idx: int, position: Vector2, down := true, device := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = idx
	event.position = position
	event.pressed = down
	event.device = device
	root.push_input(event, true)

func _drag(idx: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = idx
	event.position = position
	event.relative = relative
	root.push_input(event, true)

func _pad_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	root.push_input(event, true)

func _pad_button(button: JoyButton, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event, true)

func _at(key: String) -> Vector2:
	var circle: Vector3 = hud._circles[key]
	return Vector2(circle.x, circle.y)

func _tap(key: String) -> void:
	var position := _at(key)
	_finger(7, position)
	_finger(7, position, false)

func _capture(label: String) -> void:
	if shots.is_empty():
		return
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_expect(image.save_png(shots.path_join("hud-"+label+".png")) == OK, "Save screenshot")

func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(hud)
	hud.paused.connect(func(): pauses += 1)
	hud.camera_drag.connect(func(d: Vector2): camera += d)
	var options := {"sensitivity": 1.5, "vibration": false}
	hud.setup(options, true, true)
	var data := {
		"hero":"Жоро Антената", "level":"Българската панелка • 01", "item":"Разтегателен диван",
		"health":85.0, "time":73, "held":false, "cooldown":0.0, "distance":45.3,
		"hint":"Достави дивана до буса!", "ping":-1, "heading":0.6, "stamina":83.0
	}
	hud.refresh(data)
	hud.caption("Жоро Антената — Брат, аз вече не си усещам ръцете!")
	await process_frame
	await _capture("keys")
	_key(KEY_W)
	_key(KEY_D)
	_key(KEY_SHIFT)
	_key(KEY_E)
	var packet := hud.sample()
	_expect(packet.move.is_equal_approx(Vector2(1,-1).normalized()), "Diagonal clamp")
	_expect(packet.run and packet.grab, "Run + grab")
	packet = hud.sample()
	_expect(packet.run and not packet.grab, "Grab only once")
	_key(KEY_W,false)
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	_key(KEY_E,false)
	_key(KEY_CTRL)
	_key(KEY_G)
	_key(KEY_X)
	_key(KEY_TAB)
	packet = hud.sample()
	_expect(packet.crouch and packet.turn == 1 and packet.lift == -1 and packet.swap, "Crouch, rotate, lower, swap")
	_key(KEY_ESCAPE)
	_expect(pauses == 1 and hud.sample() == Controls.PACKET, "Pause clears held inputs")
	_key(KEY_5)
	_expect(hud.sample().command == 5 and hud.sample().command == 0, "Command once")
	_key(KEY_MINUS)
	_expect(hud.sample().command == 11, "Free command")
	_finger(8, Vector2.ZERO, true, InputEvent.DEVICE_ID_EMULATION)
	_expect(hud._fingers.is_empty(), "Ignore synthetic event")
	_finger(8, Vector2.ZERO, false)
	_expect(not hud._circles.has("adjust") and not hud._circles.has("throw"), "No cargo controls")
	await _capture("touch")
	_finger(0, _at("stick"))
	_drag(0, _at("stick")+Vector2(0,-95), Vector2(0,-95))
	_tap("run")
	_finger(1, _at("grab"))
	_finger(2, hud.size*0.5)
	_drag(2, hud.size*0.5 + Vector2(14,-2), Vector2(14,-2))
	packet = hud.sample()
	_expect(packet.move == Vector2.UP and packet.run and packet.grab, "Multitouch joystick grab run")
	_expect(camera == Vector2(21,-3), "Independent camera sensitivity")
	_finger(1, _at("grab"), false)
	_finger(2, Vector2.ZERO, false)
	data.held = true
	hud.refresh(data)
	_expect(hud._circles.has("throw"), "Cargo controls appear after grab")
	_finger(3, _at("adjust")+Vector2(0,-55))
	_tap("throw")
	packet = hud.sample()
	_expect(packet.move == Vector2.UP and packet.lift == 1 and packet.throw, "Simultaneous lift throw")
	await _capture("carry")
	_key(KEY_T)
	await _capture("keys-held")
	_key(KEY_T,false)
	_finger(77,Vector2.ZERO,false)
	_drag(3, _at("adjust")+Vector2(-55,0), Vector2(-55,55))
	packet = hud.sample()
	_expect(packet.turn == -1 and packet.lift == 0, "Adjust turn")
	_finger(3, Vector2.ZERO, false)
	_finger(0, Vector2.ZERO, false)
	_tap("crouch")
	packet = hud.sample()
	_expect(packet.move == Vector2.ZERO and packet.turn == 0 and not packet.run and packet.crouch, "Release and toggle crouch")
	for key in ["jump","special","interact","swap"]:
		_tap(key)
		_expect(hud.sample()[key] and not hud.sample()[key], "Pulse "+key)
	_tap("commands")
	_expect(hud._menu.size() == 11 and hud.sample() == Controls.PACKET, "Command overlay")
	await _capture("commands")
	_finger(6,hud._option_rect(8).get_center())
	_finger(6,Vector2.ZERO,false)
	_expect(hud.sample().command == 9, "Place crate from overlay")
	_tap("pause")
	_expect(pauses == 2, "Touch pause")
	_finger(8,_at("pause"))
	hud._process(0.85)
	_finger(8,Vector2.ZERO,false)
	_expect(hud._layout_editor.editing and not hud._layout_editor.conflict and pauses == 2, "Long press opens layout")
	var previous := _at("jump")
	_finger(9, previous)
	_drag(9, _at("grab"), Vector2.ZERO)
	_expect(hud._layout_editor.conflict and hud.sample() == Controls.PACKET, "Reject overlapping controls")
	_drag(9, previous+Vector2.UP*80, Vector2.ZERO)
	_finger(9, Vector2.ZERO, false)
	_expect(_at("jump") == previous+Vector2.UP*80, "Custom position")
	await _capture("editor")
	_finger(9, hud._layout_editor.rect(0,hud.size.x).get_center())
	_finger(9,Vector2.ZERO,false)
	_expect(_at("jump") == previous and not hud._layout_editor.editing, "Cancel reverts layout")
	options.merge({"size":1.25, "shift":96.0, "lefty":true, "opacity":0.60})
	hud.setup(options, false, false)
	data.ping = 89
	data.cooldown = 2.4
	data.hint = "Комисията следи какво се случва с мебелите."
	hud.refresh(data)
	_finger(8, Vector2.ZERO, false)
	_expect(_at("stick").x > hud.size.x*0.5 and _at("grab").x < hud.size.x*0.5, "Left-hand mirror")
	_expect(not hud._circles.has("swap") and not hud._circles.has("commands"), "Hide AI controls in co-op")
	await _capture("left")
	_key(KEY_TAB)
	_key(KEY_1)
	_key(KEY_MINUS)
	_expect(hud.sample() == Controls.PACKET, "No solo commands or switching in co-op")
	_pad_axis(JOY_AXIS_LEFT_X, 0.1)
	_expect(hud.sample().move == Vector2.ZERO, "Stick drift dead zone")
	_pad_axis(JOY_AXIS_LEFT_X, 1.0)
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.65)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.95)
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	_pad_button(JOY_BUTTON_DPAD_UP)
	packet = hud.sample()
	_expect(packet.throw and packet.run and packet.special and packet.move == Vector2.RIGHT and packet.lift == 1, "Controller move and actions")
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	_expect(not hud.sample().throw, "Trigger threshold once")
	_pad_button(JOY_BUTTON_DPAD_UP,false)
	_pad_button(JOY_BUTTON_A)
	_expect(hud.sample().jump, "Pad jump")
	hud.hide()
	_expect(hud.sample() == Controls.PACKET, "Hidden controls return neutral")
	hud.show()
	_expect(hud.sample() == Controls.PACKET, "No stuck buttons after resume")
	hud.setup(options,true,false)
	_pad_button(JOY_BUTTON_LEFT_SHOULDER)
	_pad_button(JOY_BUTTON_DPAD_RIGHT)
	_pad_button(JOY_BUTTON_A)
	_expect(hud.sample().command == 2, "Controller quick order selection")
	print("Controls: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
