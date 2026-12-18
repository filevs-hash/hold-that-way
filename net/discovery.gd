extends RefCounted
## LAN only. A host responds to a fresh challenge, never advertises the room code.
## UDP broadcast is optional: direct address entry still works on isolated Wi-Fi.
const PORT := 24568
const ADDRESS := "255.255.255.255"
const PREFIX := "HTW1"
const QUERY_BYTES := 28
const REPLY_BYTES := 18

var _socket: PacketPeerUDP
var _challenge := ""
var _next_query := 0
var _expires := 0
var _address := ADDRESS
var _port := PORT

func close() -> void:
	if _socket:
		_socket.close()
	_socket = null
	_challenge = ""

func listen(bind_ip := "*", port := PORT) -> bool:
	close()
	_socket = PacketPeerUDP.new()
	if _socket.bind(port, bind_ip) != OK:
		close()
		return false
	return true

func search(address := ADDRESS, port := PORT) -> bool:
	if not listen("*", 0):
		return false
	_address = address
	_port = port
	_challenge = PREFIX + Crypto.new().generate_random_bytes(12).hex_encode()
	_socket.set_broadcast_enabled(true)
	_next_query = 0
	_expires = Time.get_ticks_msec() + 4000
	return true

static func _digest(query: String, key: String) -> PackedByteArray:
	return (query + key).sha256_buffer().slice(0, 16)

func respond(key: String, game_port: int) -> void:
	if not _socket:
		return
	for i in mini(_socket.get_available_packet_count(), 4):
		var query := _socket.get_packet()
		if query.size() != QUERY_BYTES or query.slice(0, 4) != PREFIX.to_ascii_buffer():
			continue
		var bytes := _digest(query.get_string_from_ascii(), key)
		bytes.resize(REPLY_BYTES)
		bytes.encode_u16(16, game_port)
		if _socket.set_dest_address(_socket.get_packet_ip(), _socket.get_packet_port()) == OK:
			_socket.put_packet(bytes)

func find(key: String) -> Array:
	if not _socket:
		return []
	var now := Time.get_ticks_msec()
	if now >= _expires:
		close()
		return ["", 0]
	if now >= _next_query:
		_next_query = now + 500
		if _socket.set_dest_address(_address, _port) == OK:
			_socket.put_packet(_challenge.to_ascii_buffer())
	for i in mini(_socket.get_available_packet_count(), 8):
		var response := _socket.get_packet()
		if response.size() == REPLY_BYTES and response.slice(0, 16) == _digest(_challenge, key):
			var result := [_socket.get_packet_ip(), response.decode_u16(16)]
			close()
			return result
	return []
