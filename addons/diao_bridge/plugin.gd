@tool
extends EditorPlugin

const BRIDGE_URL := "http://127.0.0.1:8765"
const CONFIG_PATH := "user://diao_bridge.cfg"
const POLL_INTERVAL := 3.0
const SCAN_TIMEOUT := 60.0
const PROTOCOL := "diao.bridge.v1"
const ALLOWED_ACTIONS := [
	"ping",
	"editor_status",
	"refresh_filesystem",
	"run_main_scene",
	"stop_running_scene",
	"sync_project",
	"sync_and_run"
]

var _http: HTTPRequest
var _poll_timer: Timer
var _scan_timer: Timer
var _dock: VBoxContainer
var _token_edit: LineEdit
var _status_label: Label
var _command_label: Label
var _poll_button: Button
var _approve_button: Button
var _reject_button: Button

var _token := ""
var _polling := false
var _busy := false
var _request_mode := ""
var _pending: Dictionary = {}
var _scan_elapsed := 0.0
var _run_after_scan := false


func _enter_tree() -> void:
	_build_dock()
	_load_config()

	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_http_request_completed)

	_poll_timer = Timer.new()
	_poll_timer.wait_time = POLL_INTERVAL
	_poll_timer.timeout.connect(_poll_next)
	add_child(_poll_timer)

	_scan_timer = Timer.new()
	_scan_timer.wait_time = 0.5
	_scan_timer.timeout.connect(_check_scan)
	add_child(_scan_timer)

	_update_controls()
	_set_status("พร้อมตั้งค่า — เริ่มจากบันทึก Pairing Token")


func _exit_tree() -> void:
	if _poll_timer != null:
		_poll_timer.stop()
	if _scan_timer != null:
		_scan_timer.stop()
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()


func _build_dock() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "DIAO AI Bridge"
	_dock.custom_minimum_size = Vector2(270, 0)

	var title := Label.new()
	title.text = "DIAO AI BRIDGE"
	_dock.add_child(title)

	var endpoint := Label.new()
	endpoint.text = "Local endpoint: 127.0.0.1:8765"
	_dock.add_child(endpoint)

	var token_label := Label.new()
	token_label.text = "Pairing Token (เก็บไว้ในเครื่องเท่านั้น)"
	_dock.add_child(token_label)

	_token_edit = LineEdit.new()
	_token_edit.secret = true
	_token_edit.placeholder_text = "วาง Token จาก Termux"
	_dock.add_child(_token_edit)

	var save_button := Button.new()
	save_button.text = "บันทึก Token"
	save_button.pressed.connect(_save_config)
	_dock.add_child(save_button)

	var test_button := Button.new()
	test_button.text = "ทดสอบการเชื่อมต่อ"
	test_button.pressed.connect(_test_connection)
	_dock.add_child(test_button)

	_poll_button = Button.new()
	_poll_button.text = "เริ่มรับคำสั่ง"
	_poll_button.pressed.connect(_toggle_polling)
	_dock.add_child(_poll_button)

	_status_label = Label.new()
	_status_label.text = "สถานะ: ยังไม่เชื่อมต่อ"
	_dock.add_child(_status_label)

	var separator := HSeparator.new()
	_dock.add_child(separator)

	var command_title := Label.new()
	command_title.text = "คำสั่งที่รออนุมัติ"
	_dock.add_child(command_title)

	_command_label = Label.new()
	_command_label.text = "ยังไม่มีคำสั่ง"
	_dock.add_child(_command_label)

	_approve_button = Button.new()
	_approve_button.text = "อัตโนมัติ: อนุมัติคำสั่งใน Allowlist"
	_approve_button.visible = false
	_dock.add_child(_approve_button)

	_reject_button = Button.new()
	_reject_button.visible = false
	_dock.add_child(_reject_button)

	var note := Label.new()
	note.text = "ทำงานอัตโนมัติเฉพาะคำสั่งใน Allowlist จาก GitHub ส่วนตัว"
	_dock.add_child(note)

	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _load_config() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		_token = str(config.get_value("bridge", "token", ""))
		_token_edit.text = _token


func _save_config() -> void:
	_token = _token_edit.text.strip_edges()
	if _token.is_empty():
		_set_status("กรุณาวาง Pairing Token จาก Termux ก่อน")
		return

	var config := ConfigFile.new()
	config.set_value("bridge", "token", _token)
	var error := config.save(CONFIG_PATH)
	if error == OK:
		_set_status("บันทึก Token ในพื้นที่ส่วนตัวของ Godot แล้ว")
	else:
		_set_status("บันทึก Token ไม่สำเร็จ: " + error_string(error))
	_update_controls()


func _headers() -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _token
	])


func _start_request(path: String, method: int, payload: Dictionary, mode: String) -> void:
	if _busy:
		return
	if _token.is_empty():
		_set_status("ยังไม่มี Pairing Token")
		return

	_request_mode = mode
	_busy = true
	var body := ""
	if method == HTTPClient.METHOD_POST:
		body = JSON.stringify(payload)

	var error := _http.request(BRIDGE_URL + path, _headers(), method, body)
	if error != OK:
		_busy = false
		_request_mode = ""
		_set_status("เริ่ม HTTP request ไม่สำเร็จ: " + error_string(error))
	_update_controls()


func _test_connection() -> void:
	_start_request("/health", HTTPClient.METHOD_GET, {}, "health")


func _toggle_polling() -> void:
	if _token.is_empty():
		_set_status("กรุณาบันทึก Pairing Token ก่อน")
		return

	_polling = not _polling
	if _polling:
		_poll_timer.start()
		_set_status("กำลังรอคำสั่งจาก GitHub")
		_poll_next()
	else:
		_poll_timer.stop()
		_set_status("หยุดรับคำสั่งแล้ว")
	_update_controls()


func _poll_next() -> void:
	if not _polling or _busy or not _pending.is_empty():
		return
	_start_request("/next", HTTPClient.METHOD_GET, {}, "poll")


func _on_http_request_completed(
	result: int,
	response_code: int,
	_headers_received: PackedStringArray,
	body: PackedByteArray
) -> void:
	var mode := _request_mode
	_request_mode = ""
	_busy = false

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_set_status("เชื่อมต่อไม่สำเร็จ — ตรวจ Termux และ Pairing Token")
		_update_controls()
		return

	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_set_status("ได้รับข้อมูลตอบกลับที่ไม่ใช่ JSON object")
		_update_controls()
		return

	var data: Dictionary = parsed
	match mode:
		"health":
			if bool(data.get("ok", false)):
				_set_status("เชื่อมต่อ Termux สำเร็จ")
			else:
				_set_status("Termux ตอบกลับ แต่สถานะไม่พร้อม")
		"poll":
			_handle_pending_response(data)
		"approve":
			_handle_approval_response(data)
		"result", "reject":
			_pending.clear()
			_command_label.text = "ยังไม่มีคำสั่ง"
			_set_status("ส่งผลกลับไปยัง GitHub แล้ว")
		_:
			_set_status("ได้รับคำตอบจาก Bridge")
	_update_controls()


func _handle_pending_response(data: Dictionary) -> void:
	if str(data.get("status", "")) != "pending":
		return

	var command_value: Variant = data.get("command", {})
	if typeof(command_value) != TYPE_DICTIONARY:
		_set_status("รูปแบบคำสั่งไม่ถูกต้อง")
		return

	var command: Dictionary = command_value
	var action := str(command.get("action", ""))
	var request_id := str(command.get("request_id", ""))

	if str(command.get("protocol", "")) != PROTOCOL:
		_set_status("ปฏิเสธโปรโตคอลที่ไม่รู้จัก")
		return
	if not ALLOWED_ACTIONS.has(action) or request_id.is_empty():
		_set_status("ปฏิเสธคำสั่งที่ไม่อยู่ใน Allowlist")
		return

	_pending = {
		"issue_number": int(data.get("issue_number", 0)),
		"title": str(data.get("title", "")),
		"command": command
	}
	_command_label.text = "งาน: " + str(_pending.title) + "\nคำสั่ง: " + action + "\nรหัส: " + request_id
	_set_status("ตรวจผ่าน Allowlist แล้ว — กำลังดำเนินการอัตโนมัติ")
	# Only allowlisted commands from the private GitHub queue are accepted.
	# Free-form shell commands and arbitrary scripts are never executed.
	_approve_command()


func _approve_command() -> void:
	if _pending.is_empty():
		return

	var command: Dictionary = _pending.get("command", {})
	var payload := {
		"issue_number": int(_pending.get("issue_number", 0)),
		"request_id": str(command.get("request_id", ""))
	}
	_start_request("/approve", HTTPClient.METHOD_POST, payload, "approve")


func _reject_command() -> void:
	if _pending.is_empty():
		return

	var command: Dictionary = _pending.get("command", {})
	var payload := {
		"issue_number": int(_pending.get("issue_number", 0)),
		"request_id": str(command.get("request_id", "")),
		"reason": "Rejected by the device owner."
	}
	_start_request("/reject", HTTPClient.METHOD_POST, payload, "reject")


func _handle_approval_response(data: Dictionary) -> void:
	if str(data.get("status", "")) != "ok":
		_finish_result("error", str(data.get("message", "คำสั่งอนุมัติไม่สำเร็จ")))
		return

	var command: Dictionary = _pending.get("command", {})
	var action := str(command.get("action", ""))

	match action:
		"sync_project":
			_begin_filesystem_scan(false)
		"sync_and_run":
			_begin_filesystem_scan(true)
		"ping":
			_finish_result("success", "PONG — DIAO Godot Bridge พร้อมใช้งาน")
		"editor_status":
			var version_info: Dictionary = Engine.get_version_info()
			var detail := {
				"godot_version": str(version_info.get("string", "unknown")),
				"project": str(ProjectSettings.get_setting("application/config/name", "Unnamed")),
				"main_scene": str(ProjectSettings.get_setting("application/run/main_scene", "")),
				"playing": EditorInterface.is_playing_scene(),
				"playing_scene": EditorInterface.get_playing_scene()
			}
			_finish_result("success", JSON.stringify(detail))
		"refresh_filesystem":
			_begin_filesystem_scan(false)
		"run_main_scene":
			if EditorInterface.is_playing_scene():
				_finish_result("error", "มี Scene กำลังรันอยู่ กรุณาสั่ง stop_running_scene ก่อน")
			elif str(ProjectSettings.get_setting("application/run/main_scene", "")).is_empty():
				_finish_result("error", "โปรเจกต์ยังไม่ได้กำหนด Main Scene")
			else:
				EditorInterface.play_main_scene()
				_finish_result("success", "ส่งคำสั่งให้ Godot เปิด Main Scene แล้ว")
		"stop_running_scene":
			if EditorInterface.is_playing_scene():
				EditorInterface.stop_playing_scene()
				_finish_result("success", "ส่งคำสั่งหยุด Scene แล้ว")
			else:
				_finish_result("success", "ไม่มี Scene ที่กำลังรัน")
		_:
			_finish_result("error", "คำสั่งนี้ไม่รองรับ")


func _begin_filesystem_scan(run_after: bool) -> void:
	_run_after_scan = run_after
	_scan_elapsed = 0.0
	var file_system := EditorInterface.get_resource_filesystem()
	file_system.scan()
	_scan_timer.start()
	_set_status("กำลังสแกนไฟล์โปรเจกต์")
	_update_controls()


func _check_scan() -> void:
	_scan_elapsed += _scan_timer.wait_time
	var file_system := EditorInterface.get_resource_filesystem()

	if not file_system.is_scanning() and not file_system.is_importing():
		_scan_timer.stop()
		if _run_after_scan:
			if EditorInterface.is_playing_scene():
				EditorInterface.stop_playing_scene()
			if str(ProjectSettings.get_setting("application/run/main_scene", "")).is_empty():
				_finish_result("error", "ซิงก์แล้ว แต่ไม่มี Main Scene ให้รัน")
			else:
				EditorInterface.play_main_scene()
				_finish_result("success", "ซิงก์ไฟล์แล้วและส่งคำสั่งให้ Godot เปิด Main Scene")
		else:
			_finish_result("success", "ซิงก์หรือสแกนไฟล์โปรเจกต์เสร็จแล้ว")
	elif _scan_elapsed >= SCAN_TIMEOUT:
		_scan_timer.stop()
		_finish_result("error", "การสแกนไฟล์เกินเวลาที่กำหนด")


func _finish_result(status: String, detail: String) -> void:
	if _pending.is_empty():
		_set_status(detail)
		return

	var command: Dictionary = _pending.get("command", {})
	var payload := {
		"issue_number": int(_pending.get("issue_number", 0)),
		"request_id": str(command.get("request_id", "")),
		"status": status,
		"detail": detail
	}
	_start_request("/result", HTTPClient.METHOD_POST, payload, "result")


func _set_status(message: String) -> void:
	if _status_label != null:
		_status_label.text = "สถานะ: " + message


func _update_controls() -> void:
	if _poll_button != null:
		_poll_button.text = "หยุดรับคำสั่ง" if _polling else "เริ่มรับคำสั่ง"
	if _approve_button != null:
		_approve_button.disabled = _pending.is_empty() or _busy
	if _reject_button != null:
		_reject_button.disabled = _pending.is_empty() or _busy
