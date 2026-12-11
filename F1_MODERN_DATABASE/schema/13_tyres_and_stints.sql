-- 13_tyres_and_stints.sql
-- Tyre compounds and stints
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS tyre_compounds(compound_id INTEGER PRIMARY KEY,season_id INTEGER REFERENCES seasons,compound_code TEXT NOT NULL,display_name TEXT,tyre_type TEXT,UNIQUE(season_id,compound_code));
CREATE TABLE IF NOT EXISTS tyre_stints(stint_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,driver_id TEXT REFERENCES drivers,stint_number INTEGER,compound_id INTEGER REFERENCES tyre_compounds,start_lap INTEGER,end_lap INTEGER,tyre_age_start INTEGER,tyre_age_end INTEGER,degradation_value REAL,degradation_unit TEXT,degradation_method TEXT,source_status TEXT DEFAULT 'MISSING');
