-- Formula GT Modern Database: schema, FK, index and query smoke tests
-- Run AFTER applying schema/00_complete_schema.sql to a disposable SQLite database.
-- All fixture rows are rolled back. No real F1 data is inserted.
PRAGMA foreign_keys = ON;

SAVEPOINT f1_test_suite;

-- Minimal, internally consistent fixture.
INSERT INTO seasons(season_id, season_year, season_status, source_status)
VALUES (99001, 2099, 'TEST', 'SIMULATED');

INSERT INTO circuits(circuit_id, circuit_name, country, track_length_km, source_status)
VALUES ('TEST-CIRCUIT', 'Test Circuit', 'Test Country', 5.0, 'SIMULATED');

INSERT INTO drivers(driver_id, full_name, source_status)
VALUES ('TEST-DRV', 'Test Driver', 'SIMULATED');

INSERT INTO constructors(constructor_id, constructor_name, source_status)
VALUES ('TEST-TEAM', 'Test Team', 'SIMULATED');

INSERT INTO races(race_id, season_id, circuit_id, round, race_name, race_date, scheduled_laps, race_status)
VALUES (99001, 99001, 'TEST-CIRCUIT', 1, 'Test Grand Prix', '2099-01-01', 10, 'TEST');

INSERT INTO sessions(session_id, race_id, session_name, session_type, session_status, source_status)
VALUES ('TEST-SESSION', 99001, 'Test Race', 'RACE', 'TEST', 'SIMULATED');

INSERT INTO race_results(result_id, race_id, driver_id, constructor_id, grid_position, finish_position, points, laps_completed, status)
VALUES (99001, 99001, 'TEST-DRV', 'TEST-TEAM', 1, 1, 25, 10, 'Finished');

INSERT INTO lap_times(lap_time_id, session_id, driver_id, lap_number, lap_time_ms, position, source_status)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', 1, 90000, 1, 'SIMULATED');

INSERT INTO car_telemetry(telemetry_id, session_id, driver_id, timestamp_utc, speed_kph, rpm, gear, throttle_pct, source_status)
VALUES (99001, 'TEST-SESSION', 'TEST-DRV', '2099-01-01T12:00:00Z', 300, 12000, 8, 100, 'SIMULATED');

-- QUERY TEST 1: join race -> season -> circuit.
SELECT r.race_name, s.season_year, c.circuit_name
FROM races AS r
JOIN seasons AS s ON s.season_id = r.season_id
JOIN circuits AS c ON c.circuit_id = r.circuit_id
WHERE r.race_id = 99001;
-- Expected: Test Grand Prix | 2099 | Test Circuit

-- QUERY TEST 2: result joined to driver and constructor.
SELECT d.full_name, c.constructor_name, rr.finish_position, rr.points
FROM race_results AS rr
JOIN drivers AS d ON d.driver_id = rr.driver_id
JOIN constructors AS c ON c.constructor_id = rr.constructor_id
WHERE rr.race_id = 99001;
-- Expected: Test Driver | Test Team | 1 | 25

-- QUERY TEST 3: lap and telemetry lookup.
SELECT lt.lap_number, lt.lap_time_ms, ct.speed_kph
FROM lap_times AS lt
JOIN car_telemetry AS ct
  ON ct.session_id = lt.session_id AND ct.driver_id = lt.driver_id
WHERE lt.session_id = 'TEST-SESSION' AND lt.driver_id = 'TEST-DRV';
-- Expected: 1 | 90000 | 300

-- INDEX TESTS: inspect query plans; each should report SEARCH using the named index
-- when SQLite's planner selects it. Tiny fixture tables may still lead to SCAN.
EXPLAIN QUERY PLAN
SELECT race_id, finish_position FROM race_results
WHERE race_id = 99001 ORDER BY finish_position;
-- Candidate index: idx_results_race_position

EXPLAIN QUERY PLAN
SELECT lap_number, lap_time_ms FROM lap_times
WHERE session_id = 'TEST-SESSION' AND driver_id = 'TEST-DRV' AND lap_number = 1;
-- Candidate index: idx_laps_session_driver_number

EXPLAIN QUERY PLAN
SELECT speed_kph FROM car_telemetry
WHERE session_id = 'TEST-SESSION' AND driver_id = 'TEST-DRV'
ORDER BY timestamp_utc;
-- Candidate index: idx_telemetry_session_driver_time

-- INDEX INVENTORY.
SELECT name, tbl_name FROM sqlite_master
WHERE type = 'index' AND name LIKE 'idx_%'
ORDER BY name;

-- FK integrity should return zero rows.
PRAGMA foreign_key_check;

-- The test fixture is discarded.
ROLLBACK TO f1_test_suite;
RELEASE f1_test_suite;
