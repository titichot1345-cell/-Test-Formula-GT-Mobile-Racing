extends RefCounted
class_name FormulaGTHistoricalData
## Reads the Formula GT historical archive from JSON files using built-in Godot APIs.
## No SQLite extension or external plugin is required.

const DATA_DIR := "res://data/formula_gt/"
const TABLES := [
	"seasons", "circuits", "drivers", "constructors", "races",
	"sessions", "race_results", "qualifying_results", "pit_stops"
]

var _tables: Dictionary = {}
var load_error := ""

func load_all() -> bool:
	_tables.clear()
	load_error = ""
	for table_name in TABLES:
		var path := DATA_DIR + table_name + ".json"
		if not FileAccess.file_exists(path):
			load_error = "Missing JSON file: " + path
			push_error(load_error)
			return false
		var content := FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(content)
		if typeof(parsed) != TYPE_ARRAY:
			load_error = "Invalid JSON array: " + path
			push_error(load_error)
			return false
		_tables[table_name] = parsed
	return true

func is_loaded() -> bool:
	return _tables.size() == TABLES.size()

func get_rows(table_name: String) -> Array:
	var value: Variant = _tables.get(table_name, [])
	if value is Array:
		return value
	return []

func _find_one(table_name: String, field: String, expected: Variant) -> Dictionary:
	for row in get_rows(table_name):
		if row is Dictionary and String(row.get(field, "")) == String(expected):
			return row
	return {}

func get_race_by_year_round(season_year: int, round_number: int) -> Dictionary:
	for race in get_rows("races"):
		if not race is Dictionary:
			continue
		if int(race.get("round", -1)) != round_number:
			continue
		var season := _find_one("seasons", "season_id", race.get("season_id", -1))
		if int(season.get("season_year", -1)) == season_year:
			var result: Dictionary = race.duplicate(true)
			result["season"] = season
			result["circuit"] = _find_one("circuits", "circuit_id", race.get("circuit_id", ""))
			return result
	return {}

func get_race_results(season_year: int, round_number: int) -> Array:
	var race := get_race_by_year_round(season_year, round_number)
	if race.is_empty():
		return []
	var race_id := String(race.get("race_id", ""))
	var output: Array = []
	for row in get_rows("race_results"):
		if row is Dictionary and String(row.get("race_id", "")) == race_id:
			var item: Dictionary = row.duplicate(true)
			item["driver"] = _find_one("drivers", "driver_id", row.get("driver_id", ""))
			item["constructor"] = _find_one("constructors", "constructor_id", row.get("constructor_id", ""))
			output.append(item)
	output.sort_custom(func(a, b):
		return int(a.get("finish_position", 999)) < int(b.get("finish_position", 999))
	)
	return output

func get_qualifying_results(season_year: int, round_number: int) -> Array:
	var race := get_race_by_year_round(season_year, round_number)
	if race.is_empty():
		return []
	var race_id := String(race.get("race_id", ""))
	var qualifying_session_ids: Array[String] = []
	for session in get_rows("sessions"):
		if session is Dictionary and String(session.get("race_id", "")) == race_id:
			if String(session.get("session_type", "")).to_lower() == "qualifying":
				qualifying_session_ids.append(String(session.get("session_id", "")))
	var output: Array = []
	for row in get_rows("qualifying_results"):
		if row is Dictionary and qualifying_session_ids.has(String(row.get("session_id", ""))):
			var item: Dictionary = row.duplicate(true)
			item["driver"] = _find_one("drivers", "driver_id", row.get("driver_id", ""))
			item["constructor"] = _find_one("constructors", "constructor_id", row.get("constructor_id", ""))
			output.append(item)
	output.sort_custom(func(a, b):
		return int(a.get("position", 999)) < int(b.get("position", 999))
	)
	return output

func get_pit_stops(season_year: int, round_number: int) -> Array:
	var race := get_race_by_year_round(season_year, round_number)
	if race.is_empty():
		return []
	var race_id := String(race.get("race_id", ""))
	var session_ids: Array[String] = []
	for session in get_rows("sessions"):
		if session is Dictionary and String(session.get("race_id", "")) == race_id:
			session_ids.append(String(session.get("session_id", "")))
	var output: Array = []
	for row in get_rows("pit_stops"):
		if row is Dictionary and session_ids.has(String(row.get("session_id", ""))):
			var item: Dictionary = row.duplicate(true)
			item["driver"] = _find_one("drivers", "driver_id", row.get("driver_id", ""))
			output.append(item)
	return output
