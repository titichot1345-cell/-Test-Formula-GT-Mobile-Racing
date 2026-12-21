#!/usr/bin/env python3
"""Offline import of normalized, source-attributed historical race records.

No downloads, no fabricated timings, no upgrades to VERIFIED status.
Create a disposable DB from the checked-in schema, then supply a JSON bundle.
"""
import argparse
import hashlib
import json
import math
import sqlite3
from datetime import datetime
from pathlib import Path
from urllib.parse import urlparse

SCHEMA = Path(__file__).resolve().parents[1] / "F1_MODERN_DATABASE/schema/00_complete_schema.sql"


def required_str(value, name):
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"{name} must be a nonempty string")
    return value.strip()


def number(value, name, integer=False, minimum=0):
    if value is None:
        return None
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or value < minimum:
        raise ValueError(f"invalid {name}")
    if integer and value != int(value):
        raise ValueError(f"{name} must be an integer")
    return int(value) if integer else float(value)


def insert_exact(db, table, key, values):
    """Idempotent, refuse to overwrite conflicting existing values."""
    where = " AND ".join(f"{name}=?" for name in key)
    row = db.execute(f"SELECT * FROM {table} WHERE {where}", tuple(key.values())).fetchone()
    if row is not None:
        for name, value in values.items():
            if value is not None and row[name] != value:
                raise ValueError(f"Conflicting existing {table} record for {key}: {name}")
        return row
    record = {**key, **values}
    names = ",".join(record)
    placeholders = ",".join("?" for _ in record)
    db.execute(f"INSERT INTO {table} ({names}) VALUES ({placeholders})", tuple(record.values()))
    return db.execute(f"SELECT * FROM {table} WHERE {where}", tuple(key.values())).fetchone()


def import_bundle(db_path, bundle_path, simulated=False):
    raw = Path(bundle_path).read_bytes()
    data = json.loads(raw)
    name = required_str(data.get("source_name"), "source_name")
    source_url = required_str(data.get("source_url"), "source_url")
    parsed_url = urlparse(source_url)
    if parsed_url.scheme not in ("https", "http") or not parsed_url.netloc:
        raise ValueError("source_url must be HTTP(S)")
    retrieved = required_str(data.get("retrieved_at_utc"), "retrieved_at_utc")
    stamp = datetime.fromisoformat(retrieved.replace("Z", "+00:00"))
    if stamp.utcoffset() is None or stamp.utcoffset().total_seconds() != 0:
        raise ValueError("retrieved_at_utc must have UTC offset")
    year = number(data.get("season_year"), "season_year", integer=True, minimum=1950)
    if year is None:
        raise ValueError("season_year is required")
    races = data.get("races")
    if not isinstance(races, list) or not races:
        raise ValueError("races must be a nonempty array")
    status = "SIMULATED" if simulated else "UNVERIFIED"
    digest = hashlib.sha256(raw).hexdigest()
    db = sqlite3.connect(db_path)
    db.row_factory = sqlite3.Row
    try:
        db.executescript(SCHEMA.read_text())
        db.execute("PRAGMA foreign_keys=ON")
        with db:
            source = insert_exact(db, "data_sources", {"source_name": name}, {"base_url": f"{parsed_url.scheme}://{parsed_url.netloc}", "source_type": "OFFLINE_BUNDLE"})
            insert_exact(db, "raw_source_records", {"source_id": source["source_id"], "entity_type": "RACE_BUNDLE", "source_record_id": digest}, {
                "source_url": source_url, "retrieved_at_utc": retrieved, "payload_json": raw.decode("utf-8"), "payload_sha256": digest, "verification_status": status})
            season = insert_exact(db, "seasons", {"season_year": year}, {"source_status": status})
            seen_rounds = set()
            results_count = 0
            for race in races:
                round_number = number(race.get("round"), "race round", integer=True, minimum=1)
                if round_number is None or round_number in seen_rounds:
                    raise ValueError("missing or duplicate race round")
                seen_rounds.add(round_number)
                circuit = race["circuit"]
                circuit_id = required_str(circuit.get("id"), "circuit.id")
                insert_exact(db, "circuits", {"circuit_id": circuit_id}, {"circuit_name": required_str(circuit.get("name"), "circuit.name"), "country": circuit.get("country"), "city": circuit.get("city"), "source_status": status})
                race_row = insert_exact(db, "races", {"season_id": season["season_id"], "round": round_number}, {
                    "circuit_id": circuit_id, "race_name": required_str(race.get("name"), "race.name"), "race_date": race.get("date")})
                race_id = race_row["race_id"]
                session_id = f"{year}-{round_number}-race"
                insert_exact(db, "sessions", {"session_id": session_id}, {"race_id": race_id, "session_name": "Race", "session_type": "RACE", "source_status": status})
                seen_drivers = set()
                for result in race.get("results", []):
                    driver = result["driver"]
                    did = required_str(driver.get("id"), "driver.id")
                    if did in seen_drivers:
                        raise ValueError("duplicate driver result in race")
                    seen_drivers.add(did)
                    team = result["constructor"]
                    cid = required_str(team.get("id"), "constructor.id")
                    insert_exact(db, "drivers", {"driver_id": did}, {"full_name": required_str(driver.get("name"), "driver.name"), "source_status": status})
                    insert_exact(db, "constructors", {"constructor_id": cid}, {"constructor_name": required_str(team.get("name"), "constructor.name"), "source_status": status})
                    insert_exact(db, "race_results", {"race_id": race_id, "driver_id": did}, {
                        "constructor_id": cid, "grid_position": number(result.get("grid"), "grid", True),
                        "finish_position": number(result.get("position"), "position", True, 1),
                        "points": number(result.get("points"), "points"), "laps_completed": number(result.get("laps"), "laps", True),
                        "status": result.get("status"), "source_status": status})
                    results_count += 1
                for lap in race.get("lap_times", []):
                    did = required_str(lap.get("driver_id"), "lap driver")
                    if did not in seen_drivers:
                        raise ValueError("lap driver has no result in this race")
                    lap_num = number(lap.get("lap"), "lap", True, 1)
                    lap_ms = number(lap.get("time_ms"), "lap time", True, 1)
                    if lap_num is None or lap_ms is None:
                        raise ValueError("lap number/time required")
                    insert_exact(db, "lap_times", {"session_id": session_id, "driver_id": did, "lap_number": lap_num}, {
                        "lap_time_ms": lap_ms, "position": number(lap.get("position"), "lap position", True, 1), "source_status": status})
                for stop in race.get("pit_stops", []):
                    did = required_str(stop.get("driver_id"), "stop driver")
                    if did not in seen_drivers:
                        raise ValueError("pit driver has no result")
                    stop_num = number(stop.get("stop"), "stop number", True, 1)
                    if stop_num is None:
                        raise ValueError("stop number required")
                    insert_exact(db, "pit_stops", {"session_id": session_id, "driver_id": did, "stop_number": stop_num}, {
                        "lap_number": number(stop.get("lap"), "stop lap", True, 1),
                        "stationary_duration_ms": number(stop.get("stationary_ms"), "stationary duration", True),
                        "pit_lane_duration_ms": number(stop.get("lane_ms"), "lane duration", True), "source_status": status})
            if db.execute("PRAGMA foreign_key_check").fetchall():
                raise ValueError("foreign key violation")
            if db.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
                raise ValueError("integrity check failed")
        return {"races": len(seen_rounds), "results": results_count, "sha256": digest, "status": status}
    finally:
        db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database", type=Path)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--simulated", action="store_true", help="mark synthetic test fixtures SIMULATED")
    args = parser.parse_args()
    print(json.dumps(import_bundle(args.database, args.bundle, args.simulated), indent=2))
