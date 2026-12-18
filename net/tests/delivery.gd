extends SceneTree
# End-to-end headless run of the first sofa delivery. No test-only transforms,
# contact shortcuts, health changes or time changes are applied to the world.
const Rules := preload("res://core/catalog.gd")
const Delivery := preload("res://game/delivery.gd")
var online := preload("res://net/online.gd").new()
var sim
var role: String
var port: int
var room_announced := false
var starts := 0
var ready_sent := false
var controls := [Rules.empty(), Rules.empty()]
var received_at := [0, 0]
var frame := 0
var ai_frames := 0
var rejoined := false
var dropped := false
var grabbed := false
var frames_together := 0
var max_error := 0.0
var end_time := 0
var next_trace := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	port = int(args[1])
	root.add_child(online)
	online.room_changed.connect(_room)
	online.match_started.connect(_start)
	online.input_received.connect(_input_frame)
	online.state_received.connect(_apply_frame)
	online.notice.connect(_notice)
	var err: Error
	if role == "server":
		err = online.start_server(port, "127.0.0.1")
		print("LISTENING")
	else:
		var code := args[3] if args.size() > 3 else ""
		var hero := 0 if role == "owner" else 1
		err = online.join("127.0.0.1:%d" % port, code, Rules.HEROES[hero], hero, 0)
	if err != OK:
		_fail("start error %d" % err)

func _room() -> void:
	if online.slot == 0 and not room_announced:
		room_announced = true
		print("CODE ", online.room.code)
	if online.authority and ai_frames > 0 and online.room.players[1].connected and not rejoined:
		rejoined = true
		print("REJOINED, AI ticks=", ai_frames)

func _start(config: Dictionary) -> void:
	if sim:
		sim.free()
	starts += 1
	if config.level != 0 or config.mode != 0:
		_fail("incorrect scene configuration")
	sim = Delivery.new()
	root.add_child(sim)
	sim.setup(config, false, not online.authority)
	if sim.item != 1:
		_fail("expected extendable sofa")
	print("START ", role, " ", starts, " goal=", sim.route.goal)

func _notice(message: String) -> void:
	if not message.contains("Свързвам") and not end_time:
		_fail(message)

func _fail(reason: String) -> void:
	printerr("FAIL ", role, " ", reason)
	quit(1)

func _input_frame(index: int, data: Dictionary) -> void:
	# A held axis follows the latest value. A single tap survives until
	# consumed by the physics step, even if a newer axis packet arrives first.
	for key in ["grab", "jump", "special", "throw", "interact", "swap"]:
		data[key] = data[key] or controls[index][key]
	if not data.command:
		data.command = controls[index].command
	controls[index] = data
	received_at[index] = Time.get_ticks_msec()

func _apply_frame(state: Dictionary) -> void:
	if end_time:
		return
	sim.show_state(state, 1.0)
	var pos: Vector3 = sim.cargo.position
	max_error = maxf(max_error, pos.distance_to(state.ct.origin))
	for i in 2:
		max_error = maxf(max_error, sim.movers[i].position.distance_to(state.p[i][0]))
		if sim.movers[i].held != state.p[i][4]:
			_fail("grip changed in transit")
	if max_error > 0.0001 or not sim.cargo.basis.is_equal_approx(state.ct.basis):
		_fail("inconsistent pose")
	if sim.grips == 2:
		frames_together += 1
	if role == "guest" and not dropped and pos.z < -4:
		dropped = true
		print("DROP_SOCKET ", pos)
		online.call_deferred("reconnect")
	if not state.r.is_empty():
		_pass()

func _pass() -> void:
	if not sim.result.success or frames_together < 20:
		_fail("not delivered with two grips")
	elif online.authority and (ai_frames < 10 or not rejoined):
		_fail("AI takeover was not exercised")
	elif role == "guest" and starts != 2:
		_fail("did not reconnect")
	else:
		print("PASS %s pos=%s time=%.3f stars=%d health=%.2f grips=%d max_error=%.6f" % [
			role, sim.cargo.position, sim.result.time, sim.result.stars, sim.result.health,
			frames_together, max_error])
		end_time = Time.get_ticks_msec() + (900 if online.authority else 400)

func _physics_process(delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if end_time:
		if now >= end_time:
			online.leave()
			quit()
		return false
	if now > 165000:
		_fail("delivery timed out")
	if not sim:
		if not online.authority and online.slot >= 0 and not ready_sent:
			ready_sent = true
			online.ready_up(true)
		return false
	if not online.authority:
		var data := Rules.empty()
		if not grabbed:
			data.grab = true
			grabbed = true
		if sim.grips == 2:
			data.move = Vector2.UP
			data.run = true
			data.interact = Engine.get_physics_frames() % 30 == 0
		online.send_input(data)
		return false
	var robot := -1
	for i in 2:
		if not online.room.players[i].connected:
			robot = i
			ai_frames += 1
		if now - received_at[i] > 350:
			controls[i] = Rules.empty()
	sim.advance(delta, controls.duplicate(true), robot)
	for cmd in controls:
		for key in ["grab", "jump", "special", "throw", "interact", "swap"]:
			cmd[key] = false
		cmd.command = 0
	frame += 1
	if sim.time >= next_trace:
		next_trace += 4.0
		print("TRACE %.1f s  grip=%d  pos=%s" % [sim.time, sim.grips, sim.cargo.position])
	if sim.grips == 2:
		frames_together += 1
	if frame % 4 == 0 or not sim.result.is_empty():
		online.broadcast(sim.snapshot(), not sim.result.is_empty())
	if not sim.result.is_empty():
		_pass()
	return false
