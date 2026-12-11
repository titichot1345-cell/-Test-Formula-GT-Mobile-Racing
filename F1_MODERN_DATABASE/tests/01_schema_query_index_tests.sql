-- Formula GT Modern Database: regression, query, provenance and index tests
-- Run against a disposable database created from either the master schema or modules 01-16.
-- All fixture rows are rolled back. No real F1 data is inserted.
PRAGMA foreign_keys = ON;

SAVEPOINT f1_test_suite;

INSERT INTO data_sources(source_id, source_name, base_url, source_type, coverage_start_year, coverage_end_year)
VALUES (99001, 'TEST-SOURCE', 'https://example.invalid/test', 'TEST', 2099, 2099);

INSERT INTO raw_source_records(raw_record_id, source_id, entity_type, source_record_id, source_url,
  retrieved_at_utc, payload_json, verification_status)
VALUES (99001, 99001, 'TEST', 'TEST-RAW', 'https://example.invalid/test/1',
  '2099-01-01T00:00:00Z', '{"fixture":true}', 'SIMULATED');

INSERT INTO seasons(season_id, season_year, season_status, source_status)
VALUES (99001, 2099, 'TEST', 'SIMULATED');

INSERT INTO circuits(circuit_id, circuit_name, country, track_length_km, source_status)
VALUES ('TEST-CIRCUIT', 'Test Circuit', 'Test Country', 5.0, 'SIMULATED');

INSERT INTO drivers(driver_id, full_name, source_status)
VALUES ('TEST-DRV', 'Test Driver', 'SIMULATED');

INSERT INTO constructors(constructor_id, constructor_name, source_status)
VALUES ('TEST-TEAM', 'Test Team', 'SIMULATED');

INSERT INTO races(race_id, season_id, circuit_id, round, race_name, race_date, scheduled_laps,
  race_status, winner_driver_id, fastest_lap_driver_id)
VALUES (99001, 99001, 'TEST-CIRCUIT', 1, 'Test Grand Prix', '2099-01-01', 10,
  'TEST', 'TEST-DRV', 'TEST-DRV');

INSERT INTO sessions(session_id, race_id, session_name, session_type, session_status, source_status)
VALUES ('TEST-SESSION', 99001, 'Test Race', 'RACE', 'TEST', 'SIMULATED');

INSERT INTO race_results(result_id, race_id, driver_id, constructor_id, grid_position,
  finish_position, points, laps_completed, status)
VALUES (99001, 99001, 'TEST-DRV', 'TEST-TEAM', 1, 1, 25, 10, 'Finished');

INSERT INTO qualifying_results(qualifying_result_id, session_id, driver_id, constructor_id, position, status)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', 'TEST-TEAM', 1, 'TEST');

INSERT INTO lap_times(lap_time_id, session_id, driver_id, lap_number, lap_time_ms, position, source_status)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', 1, 90000, 1, 'SIMULATED');

INSERT INTO car_telemetry(telemetry_id, session_id, driver_id, timestamp_utc, speed_kph, rpm, gear, throttle_pct)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', '2099-01-01T12:00:00Z', 300, 12000, 8, 100);

INSERT INTO car_positions(position_id, session_id, driver_id, timestamp_utc, x, y, z, position, track_progress)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', '2099-01-01T12:00:00Z', 1, 2, 3, 1, 0.25);

INSERT INTO weather_samples(weather_id, session_id, timestamp_utc, air_temperature_c, track_temperature_c, humidity_pct, rainfall)
VALUES (99001, 'TEST-SESSION', '2099-01-01T12:00:00Z', 25, 31, 60, 0);

INSERT INTO race_control_events(race_control_event_id, session_id, timestamp_utc, lap_number, category, flag, message)
VALUES (99001, 'TEST-SESSION', '2099-01-01T12:00:00Z', 1, 'Flag', 'GREEN', 'Test event');

-- Expected query results: each assertion must print PASS; workflow fails on any FAIL.
SELECT 'ASSERT race_join=' || CASE WHEN (
  SELECT r.race_name || '|' || CAST(s.season_year AS TEXT) || '|' || c.circuit_name
  FROM races r JOIN seasons s ON s.season_id = r.season_id
  JOIN circuits c ON c.circuit_id = r.circuit_id WHERE r.race_id = 99001
) = 'Test Grand Prix|2099|Test Circuit' THEN 'PASS' ELSE 'FAIL' END;

SELECT 'ASSERT result_join=' || CASE WHEN (
  SELECT d.full_name || '|' || c.constructor_name || '|' || rr.finish_position || '|' || rr.points
  FROM race_results rr JOIN drivers d ON d.driver_id = rr.driver_id
  JOIN constructors c ON c.constructor_id = rr.constructor_id WHERE rr.race_id = 99001
) = 'Test Driver|Test Team|1|25.0' THEN 'PASS' ELSE 'FAIL' END;

SELECT 'ASSERT lap_telemetry=' || CASE WHEN (
  SELECT lt.lap_number || '|' || lt.lap_time_ms || '|' || ct.speed_kph
  FROM lap_times lt JOIN car_telemetry ct
    ON ct.session_id = lt.session_id AND ct.driver_id = lt.driver_id
  WHERE lt.session_id = 'TEST-SESSION' AND lt.driver_id = 'TEST-DRV'
) = '1|90000|300.0' THEN 'PASS' ELSE 'FAIL' END;

SELECT 'ASSERT safe_status_defaults=' || CASE WHEN
  (SELECT source_status FROM race_results WHERE result_id = 99001) = 'MISSING'
  AND (SELECT source_status FROM qualifying_results WHERE qualifying_result_id = 99001) = 'MISSING'
  AND (SELECT source_status FROM car_telemetry WHERE telemetry_id = 99001) = 'UNVERIFIED'
  AND (SELECT source_status FROM car_positions WHERE position_id = 99001) = 'UNVERIFIED'
  AND (SELECT source_status FROM race_control_events WHERE race_control_event_id = 99001) = 'UNVERIFIED'
  THEN 'PASS' ELSE 'FAIL' END;

-- Force each named performance index. If any index is absent or unusable, SQLite errors.
EXPLAIN QUERY PLAN SELECT * FROM raw_source_records INDEXED BY idx_raw_source_entity
WHERE entity_type = 'TEST' AND source_record_id = 'TEST-RAW';

EXPLAIN QUERY PLAN SELECT * FROM races INDEXED BY idx_races_season
WHERE season_id = 99001 ORDER BY round;

EXPLAIN QUERY PLAN SELECT * FROM race_results INDEXED BY idx_results_race_position
WHERE race_id = 99001 ORDER BY finish_position;

EXPLAIN QUERY PLAN SELECT * FROM car_telemetry INDEXED BY idx_telemetry_session_driver_time
WHERE session_id = 'TEST-SESSION' AND driver_id = 'TEST-DRV' ORDER BY timestamp_utc;

EXPLAIN QUERY PLAN SELECT * FROM car_positions INDEXED BY idx_positions_session_driver_time
WHERE session_id = 'TEST-SESSION' AND driver_id = 'TEST-DRV' ORDER BY timestamp_utc;

EXPLAIN QUERY PLAN SELECT * FROM weather_samples INDEXED BY idx_weather_session_time
WHERE session_id = 'TEST-SESSION' ORDER BY timestamp_utc;

EXPLAIN QUERY PLAN SELECT * FROM race_control_events INDEXED BY idx_race_control_session_time
WHERE session_id = 'TEST-SESSION' ORDER BY timestamp_utc;

-- The lap lookup uses the UNIQUE(session_id, driver_id, lap_number) autoindex.
EXPLAIN QUERY PLAN SELECT lap_number, lap_time_ms FROM lap_times
WHERE session_id = 'TEST-SESSION' AND driver_id = 'TEST-DRV' AND lap_number = 1;

SELECT 'ASSERT explicit_index_count=' || CASE WHEN (
  SELECT COUNT(*) FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'
) = 7 THEN 'PASS' ELSE 'FAIL' END;

SELECT name, tbl_name FROM sqlite_master
WHERE type = 'index' AND name LIKE 'idx_%'
ORDER BY name;

PRAGMA foreign_key_check;

ROLLBACK TO f1_test_suite;
RELEASE f1_test_suite;
