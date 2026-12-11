-- 09_qualifying_results.sql
-- Qualifying results
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS qualifying_results(qualifying_result_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,constructor_id TEXT REFERENCES constructors,position INTEGER,q1_ms INTEGER,q2_ms INTEGER,q3_ms INTEGER,gap_to_pole_ms INTEGER,grid_position INTEGER,tyre_compound TEXT,status TEXT,source_status TEXT NOT NULL DEFAULT 'MISSING' CHECK(source_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')),UNIQUE(session_id,driver_id));
