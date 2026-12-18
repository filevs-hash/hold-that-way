extends SceneTree
# Each process owns one transport. There are no direct calls between peers.
var net := preload("res://net/online.gd").new()
var role: String
var port: int
var expected_round := 1
var launches := 0
var printed_code := false
var made_choice := false
var ready_sent := false
var saw_drop := false
var attempted_rejoin := false
var shots := [0, 0]
var actions := [0, 0]
var frame := 0
var end_time := 0
var first := true
var last_frame := 0
var reported := false
var resuming := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	port = int(args[1])
	net._broadcast_ip = "127.0.0.1"
	net._discovery_port = int(args[2])
	root.add_child(net)
	net.room_changed.connect(_room)
	net.notice.connect(_notice)
	net.match_started.connect(_start)
	net.returned_to_lobby.connect(_lobby)
	net.input_received.connect(_input_frame)
	net.state_received.connect(_snapshot)
	var err: Error
	if role == "server":
		err = net.start_server(port, "127.0.0.1")
	elif role == "host":
		err = net.host("Бай Гунди", 0, 0, port, "127.0.0.1")
	else:
		var code := args[3] if args.size() > 3 else ""
		var automatic := role == "guest" and net._discovery_port > 0
		err = net.join("" if automatic else "127.0.0.1:%d" % port, code, "Жоро", 1, 1)
	if err != OK:
		_fail("start error %d" % err)
	elif role == "server" or role == "host":
		print("LISTENING")

func _room() -> void:
	if net.slot == 0 and not net.room.code.is_empty() and not printed_code:
		printed_code = true
		if not net.invitation().contains(net.room.code):
			_fail("invitation")
		print("CODE ", net.room.code)
	if net.room.started and not net.room.players[1].connected and not saw_drop:
		saw_drop = true
		print("PARTNER_GONE")

func _notice(message: String) -> void:
	if role == "wrong" and message.contains("код"):
		print("REJECTED")
		quit()
	elif role == "guest" and attempted_rejoin and message.contains("Свързвам"):
		print("RETRYING")
	else:
		_fail(message)

func _start(config: Dictionary) -> void:
	launches += 1
	if config.level != (12 if config.round == 1 else 24) or config.mode != 1:
		_fail("wrong level or mode %s" % str(config))
	if config.players[0].hero != 2 or config.players[1].hero != 3 or config.players[1].outfit != 5:
		_fail("choice lost")
	if not net.authority and net.slot != (1 if role == "guest" else 0):
		_fail("wrong seat")
	if launches == 2 and role == "guest":
		if config.round != 1:
			_fail("reconnect missed")
		resuming = true
		print("REJOINED")
	first = true
	last_frame = 0
	frame = 0
	print("START ", config.round)

func _lobby() -> void:
	if not saw_drop and role != "guest":
		_fail("did not see peer disconnect")
	expected_round = 2
	made_choice = false
	ready_sent = false
	shots = [0, 0]
	actions = [0, 0]
	print("LOBBY")

func _input_frame(index: int, data: Dictionary) -> void:
	if data.move.distance_to(Vector2(0.3, -0.5)) > 0.001 or absf(data.yaw + 1.77) > 0.001:
		_fail("controls drift")
	if data.turn != 1.0 or data.lift != -1.0 or not data.run or data.crouch:
		_fail("controls decoder")
	if data.grab:
		shots[index] += 1
	if data.command == 7:
		actions[index] += 1

func _snapshot(state: Dictionary) -> void:
	if not state.body is Transform3D or state.body.origin.x != state.tick:
		_fail("Transform3D changed")
	if state.spare.size() != 3072 or state.spare[100] != 234:
		_fail("fragmented frame lost bytes")
	if last_frame >= state.tick and not resuming:
		_fail("stale frame")
	resuming = false
	last_frame = state.tick
	if role == "guest" and state.tick > 10 and not attempted_rejoin:
		attempted_rejoin = true
		call_deferred("_drop")
	if net.slot == 0 and state.next:
		net.lobby()
	elif state.done:
		_pass()

func _drop() -> void:
	net.reconnect()

func _pass() -> void:
	if reported:
		return
	reported = true
	print("PASS ", role, " launches=", launches, " ping=", net.ping)
	end_time = Time.get_ticks_msec() + (550 if net.authority else 300)

func _fail(reason: String) -> void:
	printerr("FAIL ", role, " ", reason)
	quit(1)

func _physics_process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 14000:
		_fail("timeout %s" % str(net.room))
	if end_time:
		if Time.get_ticks_msec() >= end_time:
			net.leave()
			quit()
		return false
	if net.slot >= 0 and not net.room.started:
		var is_owner := net.slot == 0
		if not made_choice:
			made_choice = true
			# A guest must not be able to override the owner's map or mode.
			net.choose(2 if is_owner else 3, 5, expected_round * 12 if is_owner else 91, 1 if is_owner else 4)
		elif not ready_sent and net.room.players[net.slot].outfit == 5 and net.room.level == expected_round * 12:
			ready_sent = true
			net.ready_up(true)
	if not net.room.started:
		return false
	if net.slot >= 0:
		net.send_input({"move": Vector2(0.3, -0.5), "yaw": -1.77, "turn": 1.0, "lift": -1.0,
			"run": true, "crouch": false, "grab": first, "jump": false, "special": false,
			"interact": false, "throw": false, "swap": false, "command": 7 if first else 0})
		first = false
	if not net.authority:
		return false
	frame += 1
	if frame % 4:
		return false
	var next: bool = net.room.round == 1 and saw_drop and actions == [1, 2] and shots == actions
	var done: bool = net.room.round == 2 and actions == [1, 1] and shots == actions and frame > 12
	var payload := PackedByteArray()
	payload.resize(3072)
	payload.fill(234)
	var body := Transform3D(Basis.IDENTITY, Vector3(frame, 0.42, -7))
	net.broadcast({"body": body, "spare": payload, "tick": frame, "next": next, "done": done}, done)
	if next and role == "host":
		net.lobby()
	elif done:
		_pass()
	return false
