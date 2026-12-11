-- 08_race_results.sql
-- Race results
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS race_results(result_id INTEGER PRIMARY KEY,race_id INTEGER REFERENCES races,driver_id TEXT REFERENCES drivers,constructor_id TEXT REFERENCES constructors,grid_position INTEGER,finish_position INTEGER,position_text TEXT,points REAL,laps_completed INTEGER,status TEXT,fastest_lap_rank INTEGER,fastest_lap_time_ms INTEGER,source_status TEXT NOT NULL DEFAULT 'MISSING' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')),UNIQUE(race_id,driver_id));

-- Indexes
CREATE INDEX IF NOT EXISTS idx_results_race_position ON race_results(race_id,finish_position);
