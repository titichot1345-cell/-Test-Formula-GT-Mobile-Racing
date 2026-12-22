@tool
extends EditorPlugin

const CONFIG_PATH := "user://gpt_godot_bridge.cfg"
const PROTOCOL_VERSION := 1
const MAX_PACKET_BYTES := 16384
const MAX_COMMANDS_PER_MINUTE := 30
const AUTH_TIMEOUT_MS := 15000

var _peer: WebSocketPeer
var _panel: PanelContainer
var _endpoint_input: LineEdit
var _token_input: LineEdit
var _device_option: OptionButton
var _status_label: Label
var _log_label: RichTextLabel
var _connect_button: Button
var _authenticated := false
var _hello_sent := false
var _connect_started_ms := 0
var _rate_window_started_ms := 0
var _commands_in_window := 0


func _enter_tree() -> void:
	_build_panel()
	_load_config()
	add_control_to_bottom_panel(_panel, "GPT Bridge")
	set_process(true)
	_set_status("Disconnected")


func _exit_tree() -> void:
	_disconnect_peer()
	if _panel != null:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "GPTGodotBridgePanel"

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_child(layout)

	var heading := Label.new()
	heading.text = "GPT Godot Bridge — read-only mode"
	heading.add_theme_font_size_override("font_size", 16)
	layout.add_child(heading)

	layout.add_child(_make_field_label("Relay WebSocket URL"))
	_endpoint_input = LineEdit.new()
	_endpoint_input.placeholder_text = "wss://your-approved-relay.example/ws"
	_endpoint_input.clear_button_enabled = true
	layout.add_child(_endpoint_input)

	layout.add_child(_make_field_label("Pairing token"))
	_token_input = LineEdit.new()
	_token_input.secret = true
	_token_input.placeholder_text = "Enter the token supplied by your relay"
	layout.add_child(_token_input)

	layout.add_child(_make_field_label("This editor instance"))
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
	save_button.text = "Save settings"
	save_button.pressed.connect(_on_save_pressed)
	buttons.add_child(save_button)
	layout.add_child(buttons)

	_status_label = Label.new()
	_status_label.text = "Status: Disconnected"
	layout.add_child(_status_label)

	_log_label = RichTextLabel.new()
	_log_label.custom_minimum_size = Vector2(0, 110)
	_log_label.fit_content = false
	_log_label.scroll_following = true
	_log_label.text = "Bridge is disabled until you enter a relay URL and pairing token.\n"
	layout.add_child(_log_label)

	var note := Label.new()
	note.text = "Safety: only ping, get_project_info and get_active_scene are accepted. No remote code execution or file writes."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(note)


func _make_field_label(value: String) -> Label:
	var result := Label.new()
	result.text = value
	return result


func _load_config() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return

	_endpoint_input.text = str(config.get_value("connection", "endpoint", ""))
	_token_input.text = str(config.get_value("connection", "pairing_token", ""))

	var saved_device := str(config.get_value("connection", "device_id", "chromebook"))
	_device_option.select(1 if saved_device == "android" else 0)


func _save_config() -> void:
	var config := ConfigFile.new()
	config.set_value("connection", "endpoint", _endpoint_input.text.strip_edges())
	config.set_value("connection", "pairing_token", _token_input.text.strip_edges())
	config.set_value("connection", "device_id", _device_id())
	var error := config.save(CONFIG_PATH)
	if error == OK:
		_append_log("Settings saved locally to " + CONFIG_PATH)
	else:
		_append_log("Could not save settings. Error code: " + str(error))


func _on_save_pressed() -> void:
	_save_config()


func _on_connect_pressed() -> void:
	_disconnect_peer()

	var endpoint := _endpoint_input.text.strip_edges()
	var token := _token_input.text.strip_edges()

	if not _is_endpoint_allowed(endpoint):
		_set_status("Rejected URL")
		_append_log("Use wss:// for remote/LAN relays. Plain ws:// is allowed only for localhost testing.")
		return

	if token.length() < 16:
		_set_status("Pairing token required")
		_append_log("Pairing token must contain at least 16 characters.")
		return

	_save_config()
	_peer = WebSocketPeer.new()
	var error := _peer.connect_to_url(endpoint)
	if error != OK:
		_set_status("Connection failed")
		_append_log("WebSocket connect_to_url error: " + str(error))
		_peer = null
		return

	_authenticated = false
	_hello_sent = false
	_connect_started_ms = Time.get_ticks_msec()
	_set_status("Connecting…")
	_append_log("Connecting to configured relay as " + _device_id())


func _on_disconnect_pressed() -> void:
	_disconnect_peer()
	_set_status("Disconnected")
	_append_log("Disconnected by user.")


func _is_endpoint_allowed(endpoint: String) -> bool:
	if endpoint.begins_with("wss://"):
		return true
	return endpoint == "ws://localhost" or endpoint.begins_with("ws://localhost:") or endpoint.begins_with("ws://localhost/") or endpoint == "ws://127.0.0.1" or endpoint.begins_with("ws://127.0.0.1:") or endpoint.begins_with("ws://127.0.0.1/")


func _device_id() -> String:
	return _device_option.get_item_text(_device_option.selected)


func _disconnect_peer() -> void:
	if _peer != null:
		if _peer.get_ready_state() != WebSocketPeer.STATE_CLOSED:
			_peer.close(1000, "Editor plugin disconnected")
	_peer = null
	_authenticated = false
	_hello_sent = false
	_connect_button.disabled = false


func _process(_delta: float) -> void:
	if _peer == null:
		return

	_peer.poll()
	var state := _peer.get_ready_state()

	if state == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() - _connect_started_ms > AUTH_TIMEOUT_MS:
			_append_log("Connection timed out.")
			_disconnect_peer()
			_set_status("Timed out")
		return

	if state == WebSocketPeer.STATE_OPEN:
		_connect_button.disabled = true
		if not _hello_sent:
			_send_message({
				"type": "hello",
				"protocol_version": PROTOCOL_VERSION,
				"device_id": _device_id(),
				"project_name": str(ProjectSettings.get_setting("application/config/name", "Untitled Godot Project")),
				"pairing_token": _token_input.text.strip_edges()
			})
			_hello_sent = true
			_set_status("Authenticating…")
			_append_log("WebSocket open; waiting for relay authentication.")
		if not _authenticated and Time.get_ticks_msec() - _connect_started_ms > AUTH_TIMEOUT_MS:
			_append_log("Relay authentication timed out.")
			_disconnect_peer()
			_set_status("Authentication timed out")
			return
		_read_incoming_packets()
		return

	if state == WebSocketPeer.STATE_CLOSING:
		_set_status("Closing…")
		return

	if state == WebSocketPeer.STATE_CLOSED:
		var close_code := _peer.get_close_code()
		var close_reason := _peer.get_close_reason()
		_append_log("Connection closed (" + str(close_code) + "): " + close_reason)
		_peer = null
		_authenticated = false
		_hello_sent = false
		_connect_button.disabled = false
		_set_status("Disconnected")


func _read_incoming_packets() -> void:
	while _peer != null and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		if packet.size() > MAX_PACKET_BYTES:
			_append_log("Rejected oversized relay packet.")
			_disconnect_peer()
			_set_status("Protocol error")
			return

		if not _peer.was_string_packet():
			_append_log("Rejected non-text relay packet.")
			continue

		var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY:
			_append_log("Rejected malformed JSON packet.")
			continue

		_handle_server_message(parsed as Dictionary)


func _handle_server_message(message: Dictionary) -> void:
	var message_type := str(message.get("type", ""))

	if message_type == "auth_ok":
		_authenticated = true
		_set_status("Authenticated — read-only")
		_append_log("Relay authentication successful.")
		return

	if message_type == "auth_error":
		_append_log("Relay rejected authentication.")
		_disconnect_peer()
		_set_status("Authentication failed")
		return

	if message_type == "command":
		if not _authenticated:
			_append_log("Rejected command received before authentication.")
			return
		_handle_command(message)
		return

	if message_type == "pong":
		_append_log("Relay heartbeat received.")
		return

	_append_log("Ignored unsupported relay message type: " + message_type)


func _handle_command(message: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now - _rate_window_started_ms >= 60000:
		_rate_window_started_ms = now
		_commands_in_window = 0
	_commands_in_window += 1
	if _commands_in_window > MAX_COMMANDS_PER_MINUTE:
		_send_result(str(message.get("id", "")), false, {}, "rate_limit")
		return

	var command_id := str(message.get("id", ""))
	if command_id.is_empty() or command_id.length() > 128:
		_append_log("Rejected command with invalid ID.")
		return

	var target_device := str(message.get("target_device_id", ""))
	if target_device != _device_id() and target_device != "both":
		_send_result(command_id, false, {}, "wrong_target_device")
		_append_log("Rejected command not addressed to this device.")
		return

	var command_name := str(message.get("name", ""))
	var result: Dictionary = {}

	match command_name:
		"ping":
			result = {"message": "pong", "device_id": _device_id()}
		"get_project_info":
			var version_info := Engine.get_version_info()
			result = {
				"project_name": str(ProjectSettings.get_setting("application/config/name", "Untitled Godot Project")),
				"main_scene": str(ProjectSettings.get_setting("application/run/main_scene", "")),
				"godot_version": str(version_info.get("string", "unknown")),
				"device_id": _device_id()
			}
		"get_active_scene":
			var edited_root := EditorInterface.get_edited_scene_root()
			result = {
				"scene_path": edited_root.scene_file_path if edited_root != null else "",
				"scene_name": edited_root.name if edited_root != null else ""
			}
		_:
			_send_result(command_id, false, {}, "command_not_allowed")
			_append_log("Rejected unsupported command: " + command_name)
			return

	_send_result(command_id, true, result, "")
	_append_log("Completed read-only command: " + command_name)


func _send_result(command_id: String, ok: bool, data: Dictionary, error_code: String) -> void:
	_send_message({
		"type": "result",
		"id": command_id,
		"device_id": _device_id(),
		"ok": ok,
		"data": data,
		"error": error_code
	})


func _send_message(message: Dictionary) -> void:
	if _peer == null or _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var error := _peer.send_text(JSON.stringify(message))
	if error != OK:
		_append_log("WebSocket send error: " + str(error))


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
