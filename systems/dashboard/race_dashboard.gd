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
const SCREENS := ["TIMING", "ONBOARD", "SECTORS", "TELEMETRY", "DELTA", "PIT", "RACE CTRL"]

func setup(game_node: Node, timing_manager: RaceTimingManager) -> void:
	game = game_node
	timing = timing_manager
	_build()

func _build() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var open_button := Button.new()
	open_button.text = "LIVE"
	open_button.position = Vector2(12, 365)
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
	close.pressed.connect(_toggle_panel)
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
	if is_instance_valid(game.touch_control):
		game.touch_control.overlay_blocked = root_panel.visible
		game.touch_control._clear_driving_input()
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
	var lines := ""
	match active_screen:
		"TIMING":
			lines = "[b]POS  DRIVER       TEAM          LAP  GAP    INT   LAST / BEST[/b]\n"
			for entry in game.race_manager.get_standings():
				var tint := "#ffffff" if not bool(entry.retired) else "#ff5555"
				lines += "[color=%s]P%d  %-11s %-12s %02d  %5.2fs %5.2fs %s / %s[/color]\n" % [tint, int(entry.position), String(entry.name), String(entry.team), mini(int(entry.lap) + 1, game.race_manager.total_laps), float(entry.gap), float(entry.interval), timing.format_time(float(entry.last_lap)), timing.format_time(float(entry.best_lap))]
			lines += "%s: %s  |  %d / %d LAPS" % [game.session_mode,game.race_manager.state, mini(timing.lap_number, game.race_manager.total_laps), game.race_manager.total_laps]
		"ONBOARD":
			lines = "[b]DRIVER ONBOARD[/b]\n"
			lines += "[font_size=30][b]%03d km/h[/b][/font_size]\n" % roundi(speed)
			lines += "RPM  %05d       GEAR  %d\n" % [roundi(game.engine_rpm), game.gear]
			lines += "THROTTLE  %3d%%       BRAKE  %3d%%\n" % [roundi(game.live_throttle * 100), roundi(game.live_brake * 100)]
			lines += "DRS: %s  |  ERS: %.0f%%" % ["ON" if game.live_drs else "OFF", game.ers_energy_percent]
		"SECTORS":
			lines = "[b]SECTOR TIMING[/b]\n"
			for i in range(3):
				var value: float = timing.sector_times[i]
				var pb: float = timing.sector_personal_best[i]
				var sb: float = timing.sector_personal_best[i]
				for ai in game.ai_cars:
					var candidate:float=ai.timing.sector_personal_best[i]
					if candidate>0.0 and (sb<=0.0 or candidate<sb): sb=candidate
				var color := "#ffffff"
				if value > 0.0 and sb > 0.0 and value <= sb: color = "#bf72ff"
				elif value > 0.0 and pb > 0.0 and value <= pb: color = "#48e38a"
				elif value > pb and pb > 0.0: color = "#ffd34d"
				lines += "[color=%s]S%d  %s   PB %s   SESSION BEST %s[/color]\n" % [color, i + 1, timing.format_time(value), timing.format_time(pb), timing.format_time(sb)]
			lines += "Sector records are saved only after a valid lap."
		"TELEMETRY":
			lines = "[b]LIVE VEHICLE TELEMETRY[/b]\n"
			lines += "SPEED  %03d km/h     RPM  %05d     GEAR  %d\n" % [roundi(speed), roundi(game.engine_rpm), game.gear]
			lines += "THROTTLE  %d%%     BRAKE  %d%%\n" % [roundi(game.live_throttle * 100), roundi(game.live_brake * 100)]
			lines += "ENGINE %.0f C  |  BRAKES FL %.0f C FR %.0f C RL %.0f C RR %.0f C\n" % [game.vehicle.engine_temp_c,game.vehicle.brake_temps.FL,game.vehicle.brake_temps.FR,game.vehicle.brake_temps.RL,game.vehicle.brake_temps.RR]
			lines += "DRS %s     ERS %.0f%%\n" % ["ON" if game.live_drs else "OFF", game.ers_energy_percent]
			for id in TyreManager.IDS:
				var wheel: Dictionary = tyres.wheels[id]
				lines += "%s  %3dC  %4.1f psi  WEAR %4.1f%%  GRIP %3.0f%%  LOAD %.0fN\n" % [id, roundi(float(wheel.core_temp_c)), float(wheel.pressure_psi), float(wheel.wear), float(wheel.grip) * 100.0, float(game.vehicle.wheel_loads.get(id,0.0))]
		"DELTA":
			lines = "[b]LAP COMPARISON[/b]\n"
			lines += "CURRENT  %s\nPREVIOUS %s\nPERSONAL BEST %s\n" % [current_lap, last_lap, best_lap]
			if timing.best_lap > 0.0 and timing.last_lap > 0.0:
				var delta_time := timing.last_lap - timing.best_lap
				lines += "LAST LAP DELTA TO BEST: [color=%s]%+.3f s[/color]\n" % ["#48e38a" if delta_time <= 0.0 else "#ffd34d", delta_time]
			if timing.has_reference_delta():
				var live_delta := timing.get_reference_delta()
				lines += "LIVE POSITION DELTA: [color=%s]%+.3f s[/color]" % ["#48e38a" if live_delta <= 0.0 else "#ffd34d", live_delta]
			elif not timing.lap_valid:
				lines += "LAP INVALID — NO LIVE DELTA"
			else:
				lines += "Complete a clean reference lap to enable live position delta."
		"PIT":
			var strategy: Dictionary = TyreStrategy.recommend(tyres, game.weather_manager, maxi(0, game.race_manager.total_laps - timing.lap_number + 1))
			lines = "[b]PIT WALL / TYRE STRATEGY[/b]\n"
			lines += "CURRENT TYRE  %s\nRECOMMENDED  %s\nWEAR  %.1f%%\n" % [compound, strategy.compound, wear]
			lines += "TYRE TEMP  %.1f C\nWATER  %.2f mm\n" % [avg_temp, game.weather_manager.water_depth_mm]
			lines += "PIT BAY  MARKED OUTER LANE NEAR START LINE\n"
			lines += "PIT DURATION  %s\n" % ("%.2f s" % game.last_pit_duration if game.last_pit_duration > 0.0 else "NO PIT STOP YET")
			lines += "REMAINING LAPS  %d" % maxi(0, game.race_manager.total_laps - timing.lap_number + 1)
		"RACE CTRL":
			var rc: RaceControlManager = game.race_control
			lines = "[b]RACE CONTROL[/b]\n"
			lines += "[font_size=26]%s[/font_size]\n" % rc.flag_status
			lines += "%s\n" % rc.message
			lines += "TRACK LIMIT WARNINGS  %d\n" % rc.track_limits_warnings
			lines += "PENALTIES  %d  |  TIME +%.1fs\n" % [rc.penalties.size(),rc.time_penalty_seconds]
			lines += "PIT LANE  %s" % ("CLOSED" if rc.pit_closed else "OPEN")
	content_label.text = lines

func _tyre_age_minutes(tyres: TyreManager) -> float:
	var total := 0.0
	for id in TyreManager.IDS: total += float(tyres.wheels[id].age_seconds)
	return total / 4.0 / 60.0
