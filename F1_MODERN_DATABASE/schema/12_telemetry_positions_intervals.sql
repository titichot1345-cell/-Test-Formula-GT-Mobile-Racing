-- 12_telemetry_positions_intervals.sql
-- Telemetry, positions and timing intervals
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS car_telemetry(telemetry_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,timestamp_utc TEXT NOT NULL,speed_kph REAL,rpm INTEGER,gear INTEGER,throttle_pct REAL,brake BOOLEAN,drs_status INTEGER,source_status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')));
CREATE TABLE IF NOT EXISTS car_positions(position_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,timestamp_utc TEXT NOT NULL,x REAL,y REAL,z REAL,position INTEGER,track_progress REAL,source_status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')));
CREATE TABLE IF NOT EXISTS timing_intervals(interval_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,timestamp_utc TEXT NOT NULL,position INTEGER,gap_to_leader_ms INTEGER,interval_ms INTEGER,source_status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')));

-- Indexes
CREATE INDEX IF NOT EXISTS idx_telemetry_session_driver_time ON car_telemetry(session_id,driver_id,timestamp_utc);
CREATE INDEX IF NOT EXISTS idx_positions_session_driver_time ON car_positions(session_id,driver_id,timestamp_utc);
