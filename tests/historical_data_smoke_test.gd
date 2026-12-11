extends SceneTree
## Headless check for the JSON archive and its key relationships.

const DatabaseReader = preload("res://systems/data/formula_gt_historical_data.gd")

func _initialize() -> void:
	var database = DatabaseReader.new()
	if not database.load_all():
		push_error("Historical archive load failed: " + database.load_error)
		quit(1)
		return
	var race: Dictionary = database.get_race_by_year_round(2023, 1)
	var race_results: Array = database.get_race_results(2023, 1)
	var qualifying_results: Array = database.get_qualifying_results(2023, 1)
	var pit_stops: Array = database.get_pit_stops(2023, 1)
	if race.is_empty() or race_results.size() != 20 or qualifying_results.size() != 20 or pit_stops.size() != 50:
		push_error("Unexpected Bahrain archive rows: race=%s results=%d qualifying=%d pit_stops=%d" % [not race.is_empty(), race_results.size(), qualifying_results.size(), pit_stops.size()])
		quit(1)
		return
	print("HISTORICAL ARCHIVE OK | Bahrain GP 2023 | results=20 | qualifying=20 | pit_stops=50")
	quit(0)
