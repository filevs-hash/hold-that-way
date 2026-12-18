extends Node
## One two-player room per UDP port. The authority is either a headless server
## or the player opening a LAN room. Only that process advances the simulation.
signal room_changed
signal notice(message: String)
signal match_started(config: Dictionary)
signal returned_to_lobby
signal input_received(slot: int, data: Dictionary)
signal state_received(state: Dictionary)
signal disconnected

const PORT := 24567
const PROTOCOL := 1
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const REJOIN_MS := 90000
const MAX_SNAPSHOT := 131072
const BUTTONS := ["run", "crouch", "grab", "jump", "special", "throw", "interact", "swap"]
const INPUT_SIZE := 17
const RELIABLE := ENetPacketPeer.FLAG_RELIABLE
const SNAPSHOT := ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT
const EVENT_BUDGET := 128
const Discovery = preload("res://net/discovery.gd")

var room: Dictionary = _empty_room()
var slot := -1
var ping := 0
var authority := false
var _socket: ENetConnection
var _peers: Array[ENetPacketPeer] = [null, null]
var _tokens := ["", ""]
var _reserved_until := [0, 0]
var _pending := {}
var _rates := {}
var _last_state := PackedByteArray()
var _port := PORT
var _address := ""
var _server: ENetPacketPeer
var _login := {}
var _token := ""
var _next_try := 0
var _deadline := 0
var _retry_limit := 0
var _next_stream := 0
var _round_counter := 0
var _frame_id := 0
var _random := Crypto.new()
var _discovery := Discovery.new()
var _discovery_port := Discovery.PORT
var _broadcast_ip := Discovery.ADDRESS

static func _player(nickname := "", hero := 0, outfit := 0) -> Dictionary:
	return {
		"name": nickname.strip_edges().replace("\n", " ").replace("\r", " ").left(18),
		"hero": clampi(hero, 0, 3), "outfit": clampi(outfit, 0, 6),
		"ready": false, "connected": false,
	}

static func _empty_room() -> Dictionary:
	return {
		"code": "", "level": 0, "mode": 0, "started": false, "round": 0,
		"players": [_player(), _player("", 1)],
	}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	leave()

func start_server(port: int = PORT, bind_ip := "*") -> Error:
	leave()
	if port < 1 or port > 65535:
		notice.emit("Невалиден порт.")
		return ERR_INVALID_PARAMETER
	var listener := ENetConnection.new()
	var result := listener.create_host_bound(bind_ip, port, 8, 2)
	if result != OK:
		notice.emit("Порт %d не е достъпен." % port)
		return result
	_socket = listener
	_socket.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_port = port
	authority = true
	return OK

func host(nickname: String, hero: int, outfit: int, port: int = PORT, bind_ip := "*") -> Error:
	var result := start_server(port, bind_ip)
	if result == OK:
		_enter(null, "", nickname, hero, outfit, "")
		if not _discovery.listen(bind_ip, _discovery_port):
			notice.emit("За връзка въведи адреса от поканата.")
	return result

func join(address: String, code: String, nickname: String, hero: int, outfit: int) -> Error:
	leave()
	var parts := address.strip_edges().split(":")
	var key := code.strip_edges().to_upper()
	if parts.size() > 2 or (parts[0].is_empty() and (key.is_empty() or parts.size() > 1)) or (parts.size() == 2 and not parts[1].is_valid_int()):
		notice.emit("Въведи адрес или адрес и порт.")
		return ERR_INVALID_PARAMETER
	_port = int(parts[1]) if parts.size() == 2 else PORT
	if _port < 1 or _port > 65535 or (not key.is_empty() and key.length() != 5):
		notice.emit("Провери порта и петсимволния код.")
		return ERR_INVALID_PARAMETER
	_address = parts[0]
	_login = {"op": "join", "version": PROTOCOL, "code": key, "name": nickname.left(18),
		"hero": clampi(hero, 0, 3), "outfit": clampi(outfit, 0, 6)}
	if _address.is_empty():
		if _discovery.search(_broadcast_ip, _discovery_port):
			return OK
		_connection_failed("Въведи адреса от поканата.")
		return ERR_CANT_CONNECT
	return _connect_socket()

func _connect_socket() -> Error:
	_next_try = 0
	var client := ENetConnection.new()
	var result := client.create_host(1, 2)
	if result != OK:
		_lost()
		return result
	_socket = client
	_socket.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_server = _socket.connect_to_host(_address, _port, 2)
	if _server == null:
		_lost()
		return ERR_CANT_CONNECT
	_deadline = Time.get_ticks_msec() + 6500
	return OK

func _drop_socket() -> void:
	if _socket:
		_socket.destroy()
	_socket = null
	_server = null
	_deadline = 0
	ping = 0

func leave() -> void:
	_discovery.close()
	if _socket:
		for peer in _socket.get_peers():
			if peer.is_active():
				peer.peer_disconnect_now(1)
	_drop_socket()
	authority = false
	slot = -1
	room = _empty_room()
	_peers.fill(null)
	_tokens.fill("")
	_reserved_until.fill(0)
	_pending.clear()
	_rates.clear()
	_last_state.clear()
	_login.clear()
	_token = ""
	_next_try = 0
	_retry_limit = 0
	_next_stream = 0
	_frame_id = 0

func _connection_failed(reason: String) -> void:
	leave()
	disconnected.emit()
	notice.emit(reason)

func reconnect() -> void:
	# The rejoin ticket survives a lost socket, never an explicit leave().
	if authority or _token.is_empty():
		return
	if _server and _server.is_active():
		_server.peer_disconnect_now(0)
	_lost()

func _lost() -> void:
	_drop_socket()
	var now := Time.get_ticks_msec()
	if _token.is_empty() or (_retry_limit and now >= _retry_limit):
		_connection_failed("Няма връзка със сървъра. Провери адреса и мрежата.")
		return
	_next_try = now + 1000
	if _retry_limit == 0:
		_retry_limit = now + REJOIN_MS
		notice.emit("Връзката прекъсна. Свързвам отново…")

func invitation() -> String:
	if room.code.is_empty():
		return ""
	var ip := _address
	if authority:
		ip = "127.0.0.1"
		for address in IP.get_local_addresses():
			if address.contains(":") or address.begins_with("127.") or address.begins_with("169.254."):
				continue
			ip = address
			if address.begins_with("192.168."):
				break
	return "ДРЪЖ ОТТАМ!  %s:%d  •  код %s" % [ip, _port, room.code]

func choose(hero: int, outfit: int, level: int, mode: int) -> void:
	_request({"op": "choose", "hero": hero, "outfit": outfit, "level": level, "mode": mode})

func ready_up(value: bool) -> void:
	_request({"op": "ready", "value": value})

func lobby() -> void:
	_request({"op": "lobby"})

func _request(data: Dictionary) -> void:
	if slot < 0:
		return
	if authority:
		_control(slot, data)
	elif _server and _deadline == 0:
		_send_request(data)

func _send_request(data: Dictionary) -> void:
	_server.send(0, JSON.stringify(data).to_utf8_buffer(), RELIABLE)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if authority and slot == 0:
		_discovery.respond(room.code, _port)
	elif not _socket and _address.is_empty() and not _login.is_empty():
		var found := _discovery.find(_login.code)
		if found.size() == 2:
			if found[0].is_empty():
				_connection_failed("Не открих стаята в локалната мрежа. Въведи адреса от поканата.")
				return
			_address = found[0]
			_port = found[1]
			_connect_socket()
	if _next_try and now >= _next_try:
		_connect_socket()
	if not _socket:
		return
	# Bound per-frame work even with a slow or misbehaving client.
	for i in EVENT_BUDGET:
		var event := _socket.service(0)
		if event[0] == ENetConnection.EVENT_NONE:
			break
		if event[0] == ENetConnection.EVENT_ERROR:
			if not authority:
				_lost()
			else:
				notice.emit("Мрежова грешка в сървъра.")
			return
		var peer: ENetPacketPeer = event[1]
		match event[0]:
			ENetConnection.EVENT_CONNECT:
				peer.set_timeout(8, 1800, 4800)
				peer.ping_interval(500)
				if authority:
					_pending[peer] = now + 5000
				else:
					_login["ticket"] = _token
					_send_request(_login)
			ENetConnection.EVENT_DISCONNECT:
				if not authority:
					if event[2] == 1:
						_connection_failed("Домакинът затвори стаята.")
					else:
						_lost()
					return
				_depart(peer, event[2] == 1)
			ENetConnection.EVENT_RECEIVE:
				var bytes := peer.get_packet()
				if authority:
					_inbound(peer, event[3], bytes, now)
				else:
					_from_server(bytes)
		# A signal handler can close the room.
		if not _socket:
			return
	if authority:
		for peer in _pending.keys():
			if now >= _pending[peer]:
				_disconnect(peer)
		_release_empty(now)
	elif _deadline and now > _deadline:
		_lost()
		return
	var remote: ENetPacketPeer = _peers[1] if authority else _server
	if remote and remote.is_active():
		ping = int(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _disconnect(peer: ENetPacketPeer) -> void:
	if peer.is_active():
		peer.peer_disconnect_now(0)
	_depart(peer, false)

func _depart(peer: ENetPacketPeer, intentional: bool) -> void:
	_pending.erase(peer)
	_rates.erase(peer)
	var index := _peers.find(peer)
	if index < 0:
		return
	_peers[index] = null
	var player: Dictionary = room.players[index]
	player.connected = false
	player.ready = false
	if intentional:
		_tokens[index] = ""
		_reserved_until[index] = 0
	else:
		_reserved_until[index] = Time.get_ticks_msec() + REJOIN_MS
	_sync()

func _release_empty(now: int) -> void:
	if room.code.is_empty():
		return
	# Transfer a dedicated-room lobby after its owner leaves. Keep the
	# original seat numbers during play so AI takeover never swaps movers.
	if not room.started and not room.players[0].connected and _reserved_until[0] <= now and room.players[1].connected:
		room.players[0] = room.players[1]
		room.players[0].ready = false
		room.players[1] = _player("", 1)
		_peers[0] = _peers[1]
		_peers[1] = null
		_tokens[0] = _tokens[1]
		_tokens[1] = ""
		_reserved_until.fill(0)
		_peers[0].send(0, var_to_bytes(["welcome", 0, _tokens[0], room]), RELIABLE)
		room_changed.emit()
		return
	for i in 2:
		if room.players[i].connected or _reserved_until[i] > now:
			return
	var was_playing: bool = room.started
	room = _empty_room()
	_tokens.fill("")
	_reserved_until.fill(0)
	_last_state.clear()
	if was_playing:
		returned_to_lobby.emit()
	room_changed.emit()

func _reject(peer: ENetPacketPeer, reason: String) -> void:
	if not peer:
		notice.emit(reason)
		return
	_pending.erase(peer)
	peer.send(0, var_to_bytes(["error", reason]), RELIABLE)
	peer.peer_disconnect_later(1)

func _enter(peer: ENetPacketPeer, code: String, nickname: String, hero: int, outfit: int, ticket: String) -> void:
	var index := 0
	if not ticket.is_empty():
		index = _tokens.find(ticket)
		if index < 0 or code != room.code or (not room.players[index].connected and Time.get_ticks_msec() > _reserved_until[index]):
			_reject(peer, "Мястото вече не е запазено.")
			return
		# A client can reconnect before ENet notices its old link is down.
		if _peers[index]:
			_disconnect(_peers[index])
	elif code.is_empty():
		if not room.code.is_empty():
			_reject(peer, "Стаята вече е създадена. Използвай нейния код.")
			return
		for byte in _random.generate_random_bytes(5):
			room.code += CODE_ALPHABET[byte % 32]
	else:
		if code != room.code:
			_reject(peer, "Невалиден код за стаята.")
			return
		if room.started or room.players[1].connected or _reserved_until[1] > Time.get_ticks_msec():
			_reject(peer, "Стаята е заета. Изчакай реванша.")
			return
		index = 1
	if ticket.is_empty():
		var person := _player(nickname, hero, outfit)
		if person.name.is_empty():
			person.name = "Хамалин %d" % (index + 1)
		room.players[index] = person
		_tokens[index] = _random.generate_random_bytes(16).hex_encode()
	room.players[index].connected = true
	_reserved_until[index] = 0
	if peer:
		_pending.erase(peer)
		_peers[index] = peer
		# Each peer gets only its own reconnect secret.
		peer.send(0, var_to_bytes(["welcome", index, _tokens[index], room]), RELIABLE)
		if room.started and not _last_state.is_empty():
			peer.send(0, _last_state, RELIABLE)
	else:
		slot = index
	_sync(peer)

func _sync(skip: ENetPacketPeer = null) -> void:
	var message := var_to_bytes(["room", room])
	for peer in _peers:
		if peer and peer != skip and peer.is_active():
			peer.send(0, message, RELIABLE)
	room_changed.emit()

func _inbound(peer: ENetPacketPeer, channel: int, bytes: PackedByteArray, now: int) -> void:
	if bytes.size() > 768 or bytes.is_empty():
		_disconnect(peer)
		return
	var rate: Array = _rates.get(peer, [now, 0, 0])
	if now >= rate[0] + 1000:
		rate = [now, 0, 0]
	rate[1] += 1
	if channel == 0:
		rate[2] += 1
	_rates[peer] = rate
	if rate[1] > 170 or rate[2] > 35:
		_disconnect(peer)
		return
	var index := _peers.find(peer)
	if channel == 1:
		if index >= 0 and room.started and bytes.size() == INPUT_SIZE and bytes.decode_u32(0) == room.round:
			input_received.emit(index, _decode_input(bytes))
		return
	if channel != 0:
		return
	# Never deserialize a Variant or accept positions from a player.
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Dictionary or not data.get("op") is String:
		_disconnect(peer)
		return
	if index >= 0:
		_control(index, data)
	elif peer in _pending and data.op == "join":
		if data.get("version") != PROTOCOL:
			_reject(peer, "Различни версии на играта.")
			return
		for key in ["name", "code", "ticket"]:
			if not data.get(key) is String:
				_disconnect(peer)
				return
		if _valid_index(data.get("hero"), 3) and _valid_index(data.get("outfit"), 6):
			_enter(peer, data.code, data.name, int(data.hero), int(data.outfit), data.ticket)
		else:
			_reject(peer, "Невалиден персонаж.")

static func _valid_index(value, limit: int) -> bool:
	return (value is int or value is float) and value >= 0 and value <= limit and value == floor(value)

func _control(index: int, data: Dictionary) -> void:
	var player: Dictionary = room.players[index]
	if room.started:
		if data.op == "lobby" and (index == 0 or not room.players[0].connected):
			room.started = false
			_last_state.clear()
			for p in room.players:
				p.ready = false
			_sync()
			returned_to_lobby.emit()
		return
	match data.op:
		"choose":
			if not (_valid_index(data.get("hero"), 3) and _valid_index(data.get("outfit"), 6)):
				return
			player.hero = int(data.hero)
			player.outfit = int(data.outfit)
			player.ready = false
			if index == 0 and _valid_index(data.get("level"), 104) and _valid_index(data.get("mode"), 4):
				if room.level != int(data.level) or room.mode != int(data.mode):
					room.players[1].ready = false
				room.level = int(data.level)
				room.mode = int(data.mode)
		"ready":
			if not data.get("value") is bool:
				return
			player.ready = data.value
			if room.players.all(func(p): return p.ready and p.connected):
				_round_counter += 1
				_frame_id = 0
				room.round = _round_counter
				room.started = true
				_sync()
				match_started.emit(room.duplicate(true))
				return
		_:
			return
	_sync()

func _from_server(bytes: PackedByteArray) -> void:
	if bytes.size() > MAX_SNAPSHOT or bytes.is_empty():
		return
	var data = bytes_to_var(bytes)
	if not data is Array or data.size() < 2:
		return
	match data[0]:
		"error":
			_connection_failed(str(data[1]).left(120))
		"welcome", "room":
			var welcome: bool = data[0] == "welcome"
			if not _valid_room(data.back()):
				return
			if welcome and (data.size() != 4 or data[1] not in [0, 1] or not data[2] is String):
				return
			if not welcome and slot < 0:
				return
			var started: bool = room.started
			var previous_round: int = room.round
			if welcome:
				slot = data[1]
				_token = data[2]
				_deadline = 0
				_retry_limit = 0
			room = data.back()
			_login["code"] = room.code
			room_changed.emit()
			if room.started and (welcome or not started or previous_round != room.round):
				_frame_id = 0
				match_started.emit(room.duplicate(true))
			elif not room.started and started:
				returned_to_lobby.emit()
		"frame":
			if not room.started or data.size() != 4 or room.round != data[1]:
				return
			if data[2] is int and data[2] > _frame_id and data[3] is Dictionary:
				_frame_id = data[2]
				state_received.emit(data[3])

static func _valid_room(info) -> bool:
	if not info is Dictionary or not info.get("players") is Array or info.players.size() != 2:
		return false
	if not info.get("code") is String or info.code.length() != 5:
		return false
	if not info.get("started") is bool or not info.get("round") is int:
		return false
	if not _valid_index(info.get("level"), 104) or not _valid_index(info.get("mode"), 4):
		return false
	for player in info.players:
		if not player is Dictionary or not player.get("name") is String:
			return false
		if not player.get("connected") is bool or not player.get("ready") is bool:
			return false
		if not _valid_index(player.get("hero"), 3) or not _valid_index(player.get("outfit"), 6):
			return false
	return true

func send_input(data: Dictionary) -> void:
	if slot < 0 or not room.started:
		return
	if authority:
		input_received.emit(slot, data)
		return
	if not _server or _deadline:
		return
	var bits := 0
	for i in BUTTONS.size():
		if data.get(BUTTONS[i], false):
			bits |= (1 << i)
	var command := clampi(data.get("command", 0), 0, 11)
	var immediate := (bits & 252) != 0 or command > 0
	var now := Time.get_ticks_msec()
	if not immediate and now < _next_stream:
		return
	_next_stream = now + 30
	var bytes := PackedByteArray()
	bytes.resize(INPUT_SIZE)
	bytes.encode_u32(0, room.round)
	bytes.encode_u16(4, bits)
	bytes[6] = command
	var move: Vector2 = data.get("move", Vector2.ZERO)
	var axes := [move.x, move.y, data.get("turn", 0.0), data.get("lift", 0.0), data.get("yaw", 0.0) / PI]
	for i in 5:
		bytes.encode_s16(7 + i * 2, roundi(clampf(axes[i], -1, 1) * 32767))
	# Keep one-shot events reliable and ordered with sampled analog controls.
	_server.send(1, bytes, RELIABLE if immediate else 0)

static func _decode_input(bytes: PackedByteArray) -> Dictionary:
	var bits := bytes.decode_u16(4)
	var data := {}
	for i in BUTTONS.size():
		data[BUTTONS[i]] = (bits & (1 << i)) != 0
	data.command = clampi(bytes[6], 0, 11)
	var axis := PackedFloat32Array()
	for i in 5:
		axis.append(maxf(-1.0, bytes.decode_s16(7 + i * 2) / 32767.0))
	data.move = Vector2(axis[0], axis[1]).limit_length()
	data.turn = axis[2]
	data.lift = axis[3]
	data.yaw = axis[4] * PI
	return data

func broadcast(state: Dictionary, reliable := false) -> void:
	if not authority or not room.started:
		return
	_frame_id += 1
	var payload := var_to_bytes(["frame", room.round, _frame_id, state])
	if payload.size() > MAX_SNAPSHOT:
		push_error("Network snapshot exceeds %d bytes." % MAX_SNAPSHOT)
		return
	_last_state = payload
	for peer in _peers:
		if peer and peer.is_active():
			peer.send(1, payload, RELIABLE if reliable else SNAPSHOT)
