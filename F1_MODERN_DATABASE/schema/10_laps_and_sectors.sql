-- 10_laps_and_sectors.sql
-- Lap times and sectors
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS lap_times(lap_time_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,lap_number INTEGER NOT NULL,lap_time_ms INTEGER,position INTEGER,pit_in BOOLEAN,pit_out BOOLEAN,is_personal_best BOOLEAN,is_overall_best BOOLEAN,validity TEXT,source_status TEXT DEFAULT 'MISSING',UNIQUE(session_id,driver_id,lap_number));
CREATE TABLE IF NOT EXISTS lap_sectors(lap_sector_id INTEGER PRIMARY KEY,lap_time_id INTEGER REFERENCES lap_times,sector_number INTEGER CHECK(sector_number BETWEEN 1 AND 3),duration_ms INTEGER,UNIQUE(lap_time_id,sector_number));

-- Indexes
CREATE INDEX IF NOT EXISTS idx_laps_session_driver_number ON lap_times(session_id,driver_id,lap_number);
