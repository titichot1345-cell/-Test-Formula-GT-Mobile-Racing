-- 15_weather_and_race_control.sql
-- Weather, race control and penalties
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS weather_samples(weather_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,timestamp_utc TEXT NOT NULL,air_temperature_c REAL,track_temperature_c REAL,humidity_pct REAL,rainfall BOOLEAN,wind_speed_mps REAL,wind_direction_deg INTEGER,track_condition TEXT,source_status TEXT DEFAULT 'MISSING');
CREATE TABLE IF NOT EXISTS race_control_events(race_control_event_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,timestamp_utc TEXT,lap_number INTEGER,category TEXT,flag TEXT,scope TEXT,sector INTEGER,driver_id TEXT REFERENCES drivers,message TEXT,source_status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')));
CREATE TABLE IF NOT EXISTS penalties(penalty_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,timestamp_utc TEXT,penalty_type TEXT,value TEXT,reason TEXT,resulting_position_change INTEGER,source_status TEXT DEFAULT 'MISSING');

-- Indexes
CREATE INDEX IF NOT EXISTS idx_weather_session_time ON weather_samples(session_id,timestamp_utc);
CREATE INDEX IF NOT EXISTS idx_race_control_session_time ON race_control_events(session_id,timestamp_utc);
