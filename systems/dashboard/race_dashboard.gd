extends CanvasLayer
class_name RaceDashboard

var game: Node
var timing: RaceTimingManager
var active_screen := "TIMING"
var root_panel: PanelContainer
var content_label: RichTextLabel
var title_label: Label
var tab_buttons: Array[Button] = []
var refresh_accumulator := 0.0
const SCREENS := ["TIMING", "ONBOARD", "SECTORS", "TELEMETRY", "DELTA", "PIT", "VSC", "RACE CTRL", "ARCHIVE"]

func setup(game_node: Node, timing_manager: RaceTimingManager) -> void:
	game = game_node
	timing = timing_manager
	_build()

func _build() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var open_button := Button.new()
	open_button.text = "LIVE"
	open_button.position = Vector2(12, 12)
	open_button.custom_minimum_size = Vector2(76, 46)
	open_button.pressed.connect(_toggle_panel)
	root.add_child(open_button)
	root_panel = PanelContainer.new()
	root_panel.anchor_left = 0.08
	root_panel.anchor_top = 0.08
	root_panel.anchor_right = 0.92
	root_panel.anchor_bottom = 0.78
	root_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(root_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	root_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	title_label = Label.new()
	title_label.text = "FORMULA GT  |  LIVE TIMING"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 19)
	header.add_child(title_label)
	var close := Button.new()
	close.text = "CLOSE"
	close.pressed.connect(func(): root_panel.visible = false)
	header.add_child(close)
	var tabs := HFlowContainer.new()
	column.add_child(tabs)
	for screen in SCREENS:
		var button := Button.new()
		button.text = screen
		button.custom_minimum_size = Vector2(86, 40)
		button.pressed.connect(_select_screen.bind(screen))
		tabs.add_child(button)
		tab_buttons.append(button)
	content_label = RichTextLabel.new()
	content_label.bbcode_enabled = true
	content_label.fit_content = true
	content_label.scroll_active = true
	content_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_label.add_theme_font_size_override("normal_font_size", 16)
	column.add_child(content_label)
	root_panel.visible = false
	_select_screen("TIMING")

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.055, 0.97)
	style.border_color = Color(0.18, 0.72, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _toggle_panel() -> void:
	root_panel.visible = not root_panel.visible
	if root_panel.visible: _refresh()

func _select_screen(screen: String) -> void:
	active_screen = screen
	_refresh()

func _process(delta: float) -> void:
	if not root_panel or not root_panel.visible: return
	refresh_accumulator += delta
	if refresh_accumulator >= 0.2:
		refresh_accumulator = 0.0
		_refresh()

func _refresh() -> void:
	if not is_instance_valid(game) or content_label == null: return
	var speed := float(game.speed) * 3.6
	var current_lap := timing.format_time(timing.lap_time)
	var best_lap := timing.format_time(timing.best_lap)
	var last_lap := timing.format_time(timing.last_lap)
	var tyres: TyreManager = game.tyre_manager
	var compound := String(tyres.selected_compound)
	var wear := tyres.get_average_wear()
	var avg_temp := tyres.get_average_temperature()
	var player_entry: Dictionary = game.race_manager.entries.get("PLAYER", {})
	var remaining_laps: int = maxi(0, int(game.race_manager.total_laps) - int(player_entry.get("lap", 0)))
	var lines := ""
	match active_screen:
		"TIMING":
			lines = "[b]POS  DRIVER       TEAM          LAP  GAP    INT   LAST / BEST[/b]\n"
			for entry in game.race_manager.get_standings():
				var tint := "#ffffff" if not bool(entry.retired) else "#ff5555"
				lines += "[color=%s]P%d  %-11s %-12s %02d  %5.2fs %5.2fs %s / %s[/color]\n" % [tint, int(entry.position), String(entry.name), String(entry.team), mini(int(entry.lap) + 1, int(game.race_manager.total_laps)), float(entry.gap), float(entry.interval), timing.format_time(float(entry.last_lap)), timing.format_time(float(entry.best_lap))]
			lines += "RACE: %s  |  %d / %d LAPS" % [game.race_manager.state, timing.lap_number, game.race_manager.total_laps]
		"ONBOARD":
			lines = "[b]DRIVER ONBOARD[/b]\n"
			lines += "[font_size=30][b]%03d km/h[/b][/font_size]\n" % roundi(speed)
			lines += "RPM  %05d       GEAR  %d\n" % [roundi(game.engine_rpm), game.gear]
			lines += "THROTTLE  %3d%%       BRAKE  %3d%%\n" % [100 if game.throttle_pressed else 0, 100 if game.brake_pressed else 0]
			lines += "DRS: N/A  |  ERS: N/A (systems not implemented)"
		"SECTORS":
			lines = "[b]SECTOR TIMING[/b]\n"
			for i in range(3):
				var value: float = timing.sector_times[i]
				var pb: float = timing.sector_personal_best[i]
				var sb: float = timing.sector_session_best[i]
				var color := "#ffffff"
				if value > 0.0 and sb > 0.0 and value <= sb: color = "#bf72ff"
				elif value > 0.0 and pb > 0.0 and value <= pb: color = "#48e38a"
				elif value > pb and pb > 0.0: color = "#ffd34d"
				lines += "[color=%s]S%d  %s   PB %s   SB %s[/color]\n" % [color, i + 1, timing.format_time(value), timing.format_time(pb), timing.format_time(sb)]
			lines += "Sector delta is compared with your personal best."
		"TELEMETRY":
			lines = "[b]LIVE VEHICLE TELEMETRY[/b]\n"
			lines += "SPEED  %03d km/h     RPM  %05d     GEAR  %d\n" % [roundi(speed), roundi(game.engine_rpm), game.gear]
			lines += "THROTTLE  %d%%     BRAKE  %d%%\n" % [100 if game.throttle_pressed else 0, 100 if game.brake_pressed else 0]
			lines += "ENGINE TEMP  N/A     BRAKE TEMP  N/A\n"
			lines += "DRS  N/A     ERS  N/A\n"
			for id in TyreManager.IDS:
				var wheel: Dictionary = tyres.wheels[id]
				lines += "%s  %3dC  %4.1f psi  WEAR %4.1f%%  GRIP %3.0f%%\n" % [id, roundi(float(wheel.core_temp_c)), float(wheel.pressure_psi), float(wheel.wear), float(wheel.grip) * 100.0]
		"DELTA":
			lines = "[b]LAP COMPARISON[/b]\n"
			lines += "CURRENT  %s\nPREVIOUS %s\nPERSONAL BEST %s\n" % [current_lap, last_lap, best_lap]
			if timing.best_lap > 0.0:
				var delta_time := timing.lap_time - timing.best_lap
				lines += "CURRENT DELTA TO BEST: [color=%s]%+.3f s[/color]\n" % ["#48e38a" if delta_time <= 0.0 else "#ffd34d", delta_time]
			lines += "Track-position delta trace unlocks when a reference lap trace is recorded."
		"PIT":
			var strategy: Dictionary = TyreStrategy.recommend(tyres, game.weather_manager, remaining_laps)
			lines = "[b]PIT WALL / TYRE STRATEGY[/b]\n"
			lines += "CURRENT TYRE  %s\nRECOMMENDED  %s\nWEAR  %.1f%%\n" % [compound, strategy.compound, wear]
			lines += "TYRE TEMP  %.1f C\nWATER  %.2f mm\n" % [avg_temp, game.weather_manager.water_depth_mm]
			lines += "PIT WINDOW  %s\n" % ("PIT RECOMMENDED" if bool(strategy.get("pit_now", false)) else "MONITOR")
			lines += "STRATEGY  %s\n" % String(strategy.get("reason", "No recommendation"))
			lines += "PIT PHASE  %s\n" % game.pit_manager.phase
			lines += "PIT SPEED LIMIT  80 km/h\n"
			lines += "PIT DURATION  %s\n" % ("%.2f s" % game.last_pit_duration if game.last_pit_duration > 0.0 else "NO PIT STOP YET")
			lines += "REMAINING LAPS  %d" % remaining_laps
		"VSC":
			var vsc: VSCSectorManager = game.vsc_manager
			var profile: Dictionary = vsc.get_profile_status()
			lines = "[b]VIRTUAL SAFETY CAR — MARSHALLING SECTOR DELTA[/b]\\n"
			lines += "STATUS: %s | PROFILE: %s\\n" % ["ACTIVE" if vsc.active else "INACTIVE", profile.status]
			lines += "FIA PANELS: %d | SOURCE COORDINATES: NOT DIGITISED\\n" % profile.official_panel_count
			lines += "FIA ECU MINIMUM TIMES: NOT IN PUBLIC EVENT DATA\\n"
			var driver_status: Dictionary = vsc.get_driver_status("PLAYER")
			if driver_status.is_empty():
				lines += "Waiting for player sector timing sample.\\n"
			else:
				lines += "CURRENT %s | ELAPSED %.3fs / SIM MIN %.3fs\\n" % [driver_status.sector_id, driver_status.sector_elapsed, driver_status.minimum_time]
				lines += "LIVE DELTA: [color=%s]%+.3fs[/color]\\n" % ["#ff6666" if driver_status.current_delta < 0.0 else "#55e58a", driver_status.current_delta]
				lines += "SPEED CAP: %.1f km/h\\n" % (driver_status.speed_cap_mps * 3.6)
				lines += "VSC VIOLATIONS: %d\\n" % driver_status.violation_count
				lines += "LAST SECTOR DELTA: %+.3fs\\n" % driver_status.last_delta
			var player_penalty: float = float(game.race_manager.entries.get("PLAYER", {}).get("time_penalty_seconds", 0.0))
			lines += "PLAYER TIME PENALTY: %.1fs\\n" % player_penalty
			lines += "ACTIVE PROFILE IS SIMULATION ONLY — NOT FIA ECU TIMING."
		"RACE CTRL":
			var rc: RaceControlManager = game.race_control
			lines = "[b]RACE CONTROL[/b]\n"
			lines += "[font_size=26][color=#55e58a]%s[/color][/font_size]\n" % rc.flag_status
			lines += "%s\n" % rc.message
			lines += "TRACK LIMIT WARNINGS  %d\n" % rc.track_limits_warnings
			lines += "PENALTIES  %d\n" % rc.penalties.size()
			lines += "PIT LANE  %s" % ("CLOSED" if rc.pit_closed else "OPEN")
		"ARCHIVE":
			lines = "[b]F1 HISTORICAL ARCHIVE[/b]\n"
			lines += "[color=#ffd34d]STATIC EVENT DATA — NOT LIVE TIMING[/color]\n"
			var archive: Variant = game.historical_data
			if archive == null or not archive.is_loaded():
				lines += "[color=#ff7777]Historical JSON data could not be loaded.\n"
				lines += "Check res://data/formula_gt/ and the import guide.[/color]"
			else:
				var race_record: Dictionary = archive.get_race_by_year_round(2023, 1)
				if race_record.is_empty():
					lines += "Bahrain GP 2023 Round 1 was not found in the archive."
				else:
					var circuit: Dictionary = race_record.get("circuit", {})
					lines += "%s\n%s | %s\n" % [race_record.get("race_name", "Bahrain Grand Prix"), circuit.get("circuit_name", "Bahrain International Circuit"), race_record.get("race_date", "2023-03-05")]
					lines += "CLASSIFICATION\n"
					for item in archive.get_race_results(2023, 1):
						var driver: Dictionary = item.get("driver", {})
						var team: Dictionary = item.get("constructor", {})
						lines += "P%02d  %-18s %-12s  %2d LAPS  %4.1f PTS\n" % [int(item.get("finish_position", 0)), String(driver.get("full_name", "Unknown")), String(team.get("constructor_name", "Unknown")), int(item.get("laps_completed", 0)), float(item.get("points", 0.0))]
					lines += "\n[color=#ffd34d]Source status: PARTIALLY_VERIFIED[/color]\n"
					lines += "One event loaded. More seasons/events are not yet included."
	content_label.text = lines

func _tyre_age_minutes(tyres: TyreManager) -> float:
	var total := 0.0
	for id in TyreManager.IDS: total += float(tyres.wheels[id].age_seconds)
	return total / 4.0 / 60.0
