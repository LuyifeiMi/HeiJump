class_name NetLink
extends Node

## LAB V2 联机接入层：复用西木会馆 LAB 的会话、房间与断线重连，不自建鉴权。
##
## 登录：POST /api/login {code} 拿 zszm_lab_session Cookie
## 通道：WebSocket /ws（原生客户端不带 Origin，服务端放行）
## 协议：jump_state / jump_create / jump_join / jump_ready / jump_start /
##       jump_pose / jump_evt / jump_leave / jump_ping

signal view_changed(view: Dictionary)
signal peer_moved(pid: String, pos: Vector3, alive: bool)
signal game_event(kind: String, pid: String, pos: Vector3)
signal link_error(code: String)
signal link_ready()
signal link_down(reason: String)

var base := "http://127.0.0.1:18300"
var session := ""
var connected := false
var room: Dictionary = {}
var my_pid := ""
var my_role := ""
var server_offset := 0.0
var last_view_at := 0.0

var _http: HTTPRequest
var _ws := WebSocketPeer.new()
var _want_ws := false
var _ping_sent := 0.0
var _code := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_login_done)
	_ws.inbound_buffer_size = 1 << 18
	set_process(true)

## 登录 + 建链；成功后发 link_ready
func login_and_connect(code: String, host: String = "") -> void:
	_code = code.strip_edges()
	if host != "":
		base = host.rstrip("/")
	if _code == "":
		link_error.emit("no_code")
		return
	var url := base + "/api/login"
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify({"code": _code}))
	if err != OK:
		link_error.emit("http")

func _on_login_done(_result: int, code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	if code != 200:
		link_error.emit("login_rejected")
		return
	for h in headers:
		var low := h.to_lower()
		if low.begins_with("set-cookie:"):
			var kv := h.substr(11).strip_edges()
			var semi := kv.find(";")
			var pair := kv if semi < 0 else kv.substr(0, semi)
			if pair.begins_with("zszm_lab_session="):
				session = pair.substr(18)
	if session == "":
		link_error.emit("no_session")
		return
	_want_ws = true
	_ws = WebSocketPeer.new()
	_ws.handshake_headers = PackedStringArray(["Cookie: zszm_lab_session=" + session])
	var ws_url := base.replace("https://", "wss://").replace("http://", "ws://") + "/ws"
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		link_error.emit("ws_connect")
		_want_ws = false

func _process(dt: float) -> void:
	if not _want_ws:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not connected:
			connected = true
			send({"t": "hello", "client": "godot", "version": "hefu-jump-1"})
			ping()
			link_ready.emit()
		while _ws.get_available_packet_count() > 0:
			var txt := _ws.get_packet().get_string_from_utf8()
			_handle(txt)
		_ping_sent += dt
		if _ping_sent > 5.0:
			ping()
	elif st == WebSocketPeer.STATE_CLOSED and connected:
		connected = false
		room = {}
		link_down.emit("closed")

func _handle(txt: String) -> void:
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return
	var kind := str(data.get("t", ""))
	match kind:
		"jump_state":
			if data.has("server_time"):
				server_offset = float(data["server_time"]) - Time.get_unix_time_from_system()
			room = data.get("room", null) if typeof(data.get("room")) == TYPE_DICTIONARY else {}
			last_view_at = now()
			if room != null and not room.is_empty():
				var seats: Array = room.get("seats", [])
				for s in seats:
					if s.get("pid", "") == my_pid:
						my_role = str(s.get("role", my_role))
			view_changed.emit(room)
		"jump_peer":
			peer_moved.emit(str(data.get("pid", "")),
				Vector3(float(data.get("x", 0.0)), float(data.get("y", 0.0)), float(data.get("z", 0.0))),
				bool(data.get("alive", true)))
		"jump_evt":
			game_event.emit(str(data.get("kind", "")), str(data.get("pid", "")),
				Vector3(float(data.get("x", 0.0)), float(data.get("y", 0.0)), float(data.get("z", 0.0))))
		"jump_pong":
			var c = data.get("c", null)
			if typeof(c) == TYPE_FLOAT or typeof(c) == TYPE_INT:
				var rtt := Time.get_unix_time_from_system() - float(c)
				server_offset = float(data["server_time"]) - (Time.get_unix_time_from_system() - rtt * 0.5)
		"jump_error":
			link_error.emit(str(data.get("code", "?")))
		"admission":
			link_error.emit("admission_" + str(data.get("state", "?")))

func now() -> float:
	return Time.get_unix_time_from_system() + server_offset

func pid_self() -> String:
	return my_pid if my_pid != "" else _resolve_pid()

func _resolve_pid() -> String:
	return my_pid

func send(obj: Dictionary) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(obj))

func ping() -> void:
	_ping_sent = 0.0
	send({"t": "jump_ping", "c": Time.get_unix_time_from_system()})

func create_room() -> void:
	send({"t": "jump_create"})

func join_room() -> void:
	send({"t": "jump_join"})

func set_ready(on: bool) -> void:
	send({"t": "jump_ready", "ready": on})

func start(level: int) -> void:
	send({"t": "jump_start", "level": level})

func pose(p: Vector3) -> void:
	send({"t": "jump_pose", "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01)})

func event(kind: String, p: Vector3) -> void:
	send({"t": "jump_evt", "kind": kind, "x": p.x, "y": p.y, "z": p.z})

func leave() -> void:
	send({"t": "jump_leave"})

func is_running() -> bool:
	return not room.is_empty() and str(room.get("phase", "")) == "running"

func t0() -> float:
	return float(room.get("t0", 0.0)) if not room.is_empty() else 0.0

func my_seat() -> Dictionary:
	for s in room.get("seats", []):
		if str(s.get("pid", "")) == my_pid:
			return s
	return {}
