# Offline historical race data import

The checked-in offline Python importer accepts a user-supplied **normalized** JSON source bundle and stores its exact bytes as text and SHA-256 in raw_source_records. It explicitly marks historical data UNVERIFIED unless it is a synthetic test fixture (SIMULATED). It does not obtain or verify official data, infer missing pit times, or overwrite conflicting records. Use a fresh local database; do not publish the fixture as historical data.

```sh
python3 tools/import_race_records.py local-races.sqlite source-bundle.json
python3 tests/test_import_race_records.py
```

Bundle fields:
- source_name, source_url (original HTTP(S) source), retrieved_at_utc (UTC ISO timestamp), season_year.
- races array: round, name, optional date, circuit (id, name, optional country, city).
- results array per race: driver (id, name), constructor (id, name), optional grid, position, points, laps, status.
- optional lap_times: driver_id, lap, time_ms, optional position.
- optional pit_stops: driver_id, stop, optional lap, stationary_ms, lane_ms. Unknown times remain NULL.

Preserve the original source download separately before normalizing. A normalized bundle hash identifies the exact imported bundle, not the original upstream file. Retrieve actual 2023 records from permitted sources and independently verify completeness and accuracy before marking historical data verified. Qualifying datasets, telemetry, positions, stints and race-control feeds are not ingested by this initial importer.
