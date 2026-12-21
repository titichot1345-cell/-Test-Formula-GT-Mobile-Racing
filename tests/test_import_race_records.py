import hashlib
import json
import sqlite3
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools.import_race_records import import_bundle


def main():
    with tempfile.TemporaryDirectory() as folder:
        database = Path(folder) / "fixture.sqlite"
        bundle = Path(folder) / "sample.json"
        data = {"source_name": "Synthetic fixture", "source_url": "https://example.invalid/fixture",
                "retrieved_at_utc": "2026-12-21T00:00:00Z", "season_year": 2099,
                "races": [{"round": 1, "name": "Synthetic race", "circuit": {"id": "test", "name": "Test"},
                           "results": [{"driver": {"id": "d", "name": "Test Driver"}, "constructor": {"id": "t", "name": "Test Team"},
                                        "grid": 1, "position": 1, "points": 25, "laps": 2}],
                           "lap_times": [{"driver_id": "d", "lap": 1, "time_ms": 90000}],
                           "pit_stops": [{"driver_id": "d", "stop": 1, "lap": 1, "stationary_ms": 2200}]}]}
        bundle.write_text(json.dumps(data))
        first = import_bundle(database, bundle, simulated=True)
        assert first["sha256"] == hashlib.sha256(bundle.read_bytes()).hexdigest()
        assert import_bundle(database, bundle, simulated=True) == first
        with sqlite3.connect(database) as db:
            assert db.execute("SELECT count(*) FROM race_results").fetchone()[0] == 1
            assert db.execute("SELECT source_status FROM race_results").fetchone()[0] == "SIMULATED"
            assert db.execute("SELECT lap_time_ms FROM lap_times").fetchone()[0] == 90000
            assert db.execute("SELECT pit_lane_duration_ms FROM pit_stops").fetchone()[0] is None
            assert db.execute("SELECT count(*) FROM raw_source_records").fetchone()[0] == 1
        data["races"][0]["results"][0]["points"] = 99
        bundle.write_text(json.dumps(data))
        try:
            import_bundle(database, bundle, simulated=True)
        except ValueError:
            pass
        else:
            raise AssertionError("conflicting points were accepted")
        with sqlite3.connect(database) as db:
            assert db.execute("SELECT points FROM race_results").fetchone()[0] == 25
            assert db.execute("SELECT count(*) FROM raw_source_records").fetchone()[0] == 1
    print("Offline historical race import provenance and rollback checks passed")


if __name__ == "__main__":
    main()
