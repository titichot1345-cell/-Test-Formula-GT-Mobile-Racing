-- 14_pit_stops.sql
-- Pit stops
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS pit_stops(pit_stop_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,stop_number INTEGER,lap_number INTEGER,pit_entry_utc TEXT,stationary_duration_ms INTEGER,pit_lane_duration_ms INTEGER,pit_exit_utc TEXT,old_compound TEXT,new_compound TEXT,strategy_label TEXT,source_status TEXT DEFAULT 'MISSING',UNIQUE(session_id,driver_id,stop_number));
