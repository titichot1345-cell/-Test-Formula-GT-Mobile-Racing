@tool
extends EditorPlugin

const CONFIG_PATH := "user://gpt_godot_bridge.cfg"
const POLL_INTERVAL_SECONDS := 5.0
const REQUEST_TIMEOUT_SECONDS := 10.0
const MAX_TOKEN_LENGTH := 256

var _panel: PanelContainer
var _relay_input: LineEdit
var _token_input: LineEdit
var _device_option: OptionButton
var _status_label: Label
var _log_label: RichTextLabel
var _connect_button: Button

var _poll_http: HTTPRequest
var _result_http: HTTPRequest
var _poll_timer: Timer

var _running := false
var _poll_pending := false
var _relay_base_url := ""
var _device_token := ""


func _enter_tree() -> void:
	_build_panel()
	_create_network_nodes()
	_load_config()
	add_control_to_bottom_panel(_panel, "GPT Bridge")
	_set_status("Disconnected")


func _exit_tree() -> void:
	_stop_bridge()
	if _panel != null:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null
	if _poll_timer != null:
		_poll_timer.queue_free()
		_poll_timer = null
	if _poll_http != null:
		_poll_http.queue_free()
		_poll_http = null
	if _result_http != null:
		_result_http.queue_free()
		_result_http = null


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "GPTGodotBridgePanel"

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_child(layout)

	var heading := Label.new()
	heading.text = "GPT Godot Bridge — read-only"
	heading.add_theme_font_size_override("font_size", 16)
	layout.add_child(heading)

	layout.add_child(_make_label("Relay HTTPS URL"))
	_relay_input = LineEdit.new()
	_relay_input.placeholder_text = "https://your-worker.workers.dev"
	_relay_input.clear_button_enabled = true
	layout.add_child(_relay_input)

	layout.add_child(_make_label("Device token (not saved)"))
	_token_input = LineEdit.new()
	_token_input.secret = true
	_token_input.placeholder_text = "Paste this device's private token"
	layout.add_child(_token_input)

	layout.add_child(_make_label("This editor device"))
	_device_option = OptionButton.new()
	_device_option.add_item("chromebook")
	_device_option.add_item("android")
	layout.add_child(_device_option)

	var buttons := HBoxContainer.new()
	_connect_button = Button.new()
	_connect_button.text = "Connect"
	_connect_button.pressed.connect(_on_connect_pressed)
	buttons.add_child(_connect_button)

	var disconnect_button := Button.new()
	disconnect_button.text = "Disconnect"
	disconnect_button.pressed.connect(_on_disconnect_pressed)
	buttons.add_child(disconnect_button)

	var save_button := Button.new()
	save_button.text = "Save URL/device"
	save_button.pressed.connect(_on_save_pressed)
	buttons.add_child(save_button)
	layout.add_child(buttons)

	_status_label = Label.new()
	_status_label.text = "Status: Disconnected"
	layout.add_child(_status_label)

	_log_label = RichTextLabel.new()
	_log_label.custom_minimum_size = Vector2(0, 130)
	_log_label.fit_content = false
	_log_label.scroll_following = true
	_log_label.text = "Bridge is disabled until a relay URL and device token are supplied.\n"
	layout.add_child(_log_label)

	var note := Label.new()
	note.text = "Allowed actions: ping, read project info, read active scene. No remote code execution or project writes. Poll interval: 5 seconds."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(note)


func _make_label(value: String) -> Label:
	var result := Label.new()
	result.text = value
	return result


func _create_network_nodes() -> void:
	_poll_http = HTTPRequest.new()
	_poll_http.timeout = REQUEST_TIMEOUT_SECONDS
	_poll_http.request_completed.connect(_on_poll_completed)
	add_child(_poll_http)

	_result_http = HTTPRequest.new()
	_result_http.timeout = REQUEST_TIMEOUT_SECONDS
	_result_http.request_completed.connect(_on_result_completed)
	add_child(_result_http)

	_poll_timer = Timer.new()
	_poll_timer.wait_time = POLL_INTERVAL_SECONDS
	_poll_timer.one_shot = false
	_poll_timer.timeout.connect(_poll_once)
	add_child(_poll_timer)


func _load_config() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return

	_relay_input.text = str(config.get_value("connection", "relay_url", ""))
	var saved_device := str(config.get_value("connection", "device_id", "chromebook"))
	_device_option.select(1 if saved_device == "android" else 0)


func _save_config() -> void:
	var config := ConfigFile.new()
	config.set_value("connection", "relay_url", _relay_input.text.strip_edges())
	config.set_value("connection", "device_id", _device_id())
	# Remove any token saved by the previous WebSocket prototype.
	config.erase_section_key("connection", "pairing_token")
	var error := config.save(CONFIG_PATH)
	if error == OK:
		_append_log("Relay URL and device ID saved locally. Token is not stored.")
	else:
		_append_log("Could not save settings. Error code: " + str(error))


func _on_save_pressed() -> void:
	_save_config()


func _on_connect_pressed() -> void:
	_stop_bridge()

	var endpoint := _normalize_base_url(_relay_input.text.strip_edges())
	var token := _token_input.text.strip_edges()

	if endpoint.is_empty():
		_set_status("Invalid relay URL")
		_append_log("Use HTTPS for remote relays. HTTP is allowed only for localhost testing.")
		return

	if token.length() < 32 or token.length() > MAX_TOKEN_LENGTH:
		_set_status("Device token required")
		_append_log("Use the device-specific secret configured by the relay administrator.")
		return

	_relay_base_url = endpoint
	_device_token = token
	_running = true
	_poll_pending = false
	_connect_button.disabled = true
	_save_config()
	_set_status("Connecting — HTTPS polling")
	_append_log("Starting read-only polling as " + _device_id() + ".")
	_poll_once()
	_poll_timer.start()


func _normalize_base_url(value: String) -> String:
	var endpoint := value
	while endpoint.ends_with("/"):
		endpoint = endpoint.substr(0, endpoint.length() - 1)

	if endpoint.begins_with("https://"):
		return endpoint

	var is_localhost := (
		endpoint == "http://localhost"
		or endpoint.begins_with("http://localhost:")
		or endpoint.begins_with("http://localhost/")
		or endpoint == "http://127.0.0.1"
		or endpoint.begins_with("http://127.0.0.1:")
		or endpoint.begins_with("http://127.0.0.1/")
	)
	return endpoint if is_localhost else ""


func _device_id() -> String:
	return _device_option.get_item_text(_device_option.selected)


func _auth_headers() -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _device_token
	])


func _project_metadata() -> Dictionary:
	var version_info := Engine.get_version_info()
	return {
		"device_id": _device_id(),
		"project_name": str(ProjectSettings.get_setting("application/config/name", "Untitled Godot Project")),
		"godot_version": str(version_info.get("string", "unknown"))
	}


func _poll_once() -> void:
	if not _running or _poll_http == null or _poll_pending:
		return

	var error := _poll_http.request(
		_relay_base_url + "/device/poll",
		_auth_headers(),
		HTTPClient.METHOD_POST,
		JSON.stringify(_project_metadata())
	)

	if error != OK:
		_set_status("Poll request failed")
		_append_log("Could not start HTTPS poll. Error: " + str(error))
		return

	_poll_pending = true


func _on_poll_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	_poll_pending = false
	if not _running:
		return

	if result != HTTPRequest.RESULT_SUCCESS:
		_set_status("Relay unavailable — retrying")
		_append_log("Poll network result: " + str(result))
		return

	if response_code == 401:
		_stop_bridge()
		_set_status("Device token rejected")
		_append_log("Relay rejected this device token. Check the token and selected device.")
		return

	if response_code != 200:
		_set_status("Relay error — retrying")
		_append_log("Poll HTTP status: " + str(response_code))
		return

	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_append_log("Relay returned invalid JSON.")
		return

	var payload := parsed as Dictionary
	if payload.get("ok", false) != true:
		_append_log("Relay poll response did not report success.")
		return

	_set_status("Connected — waiting for commands")
	var command_value: Variant = payload.get("command", null)
	if typeof(command_value) == TYPE_DICTIONARY:
		_handle_command(command_value as Dictionary)


func _handle_command(command: Dictionary) -> void:
	var command_id := str(command.get("id", ""))
	var target_device := str(command.get("target_device_id", ""))
	var command_name := str(command.get("name", ""))

	if command_id.is_empty() or command_id.length() > 80:
		_append_log("Rejected command with an invalid ID.")
		return

	if target_device != _device_id():
		_post_result(command_id, false, {}, "wrong_target_device")
		_append_log("Rejected a command addressed to another device.")
		return

	var data: Dictionary = {}
	match command_name:
		"ping":
			data = {"message": "pong", "device_id": _device_id()}
		"get_project_info":
			var version_info := Engine.get_version_info()
			data = {
				"project_name": str(ProjectSettings.get_setting("application/config/name", "Untitled Godot Project")),
				"main_scene": str(ProjectSettings.get_setting("application/run/main_scene", "")),
				"godot_version": str(version_info.get("string", "unknown")),
				"device_id": _device_id()
			}
		"get_active_scene":
			var edited_root := EditorInterface.get_edited_scene_root()
			data = {
				"scene_path": edited_root.scene_file_path if edited_root != null else "",
				"scene_name": edited_root.name if edited_root != null else ""
			}
		_:
			_post_result(command_id, false, {}, "command_not_allowed")
			_append_log("Rejected unsupported command: " + command_name)
			return

	_post_result(command_id, true, data, "")
	_append_log("Completed read-only command: " + command_name)


func _post_result(
	command_id: String,
	ok: bool,
	data: Dictionary,
	error_code: String
) -> void:
	if not _running or _result_http == null:
		return
	if _result_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_append_log("Result channel is busy; command may time out.")
		return

	var payload := {
		"id": command_id,
		"device_id": _device_id(),
		"ok": ok,
		"data": data,
		"error": error_code
	}
	var request_error := _result_http.request(
		_relay_base_url + "/device/result",
		_auth_headers(),
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if request_error != OK:
		_append_log("Could not submit command result. Error: " + str(request_error))


func _on_result_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	_body: PackedByteArray
) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_append_log("Result network error: " + str(result))
	elif response_code != 200:
		_append_log("Result HTTP status: " + str(response_code))


func _on_disconnect_pressed() -> void:
	_stop_bridge()
	_set_status("Disconnected")
	_append_log("Disconnected by user.")


func _stop_bridge() -> void:
	_running = false
	_poll_pending = false
	if _poll_timer != null:
		_poll_timer.stop()
	if _poll_http != null and _poll_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_poll_http.cancel_request()
	if _result_http != null and _result_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_result_http.cancel_request()
	_relay_base_url = ""
	_device_token = ""
	if _connect_button != null:
		_connect_button.disabled = false


func _set_status(value: String) -> void:
	if _status_label != null:
		_status_label.text = "Status: " + value


func _append_log(value: String) -> void:
	if _log_label == null:
		return
	var lines := _log_label.text.split("\n", false)
	lines.append(value)
	while lines.size() > 30:
		lines.pop_front()
	_log_label.text = "\n".join(lines) + "\n"
