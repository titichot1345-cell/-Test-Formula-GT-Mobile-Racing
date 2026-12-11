# Formula GT — Godot 4 plugin-free import

1. Extract the bundle ZIP.
2. Copy the contents of godot_data/ into your Godot project at res://data/formula_gt/.
3. Copy FormulaGTDatabase.gd into res://scripts/FormulaGTDatabase.gd.
4. Use this GDScript:

    var formula_db := FormulaGTDatabase.new()

    func _ready() -> void:
        if not formula_db.load_all():
            push_error("Could not load Formula GT event data")
            return
        var race_results := formula_db.get_race_results(2023, 1)
        print("Bahrain 2023 result rows: ", race_results.size())
        var qualifying := formula_db.get_qualifying_results(2023, 1)
        print("Qualifying rows: ", qualifying.size())

No paid plugin, SQLite GDExtension, Android native library, or online service is needed at runtime.
The SQLite database remains included for archiving, inspection, and future expansion.
Current data scope is Bahrain GP 2023 Round 1 only. Respect source_status; do not treat missing values as zero.
