-- 11_overtaking_events.sql
-- Overtaking events
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS overtaking_events(event_id INTEGER PRIMARY KEY,session_id TEXT REFERENCES sessions,overtaking_driver_id TEXT REFERENCES drivers,overtaken_driver_id TEXT REFERENCES drivers,lap_number INTEGER,event_timestamp_utc TEXT,previous_position INTEGER,new_position INTEGER,track_sector INTEGER,track_location TEXT,speed_delta_kph REAL,gap_before_ms INTEGER,gap_after_ms INTEGER,drs_used BOOLEAN,event_type TEXT CHECK(event_type IN('VERIFIED_ON_TRACK','PIT_CYCLE','PENALTY_CHANGE','UNVERIFIED')),verification_status TEXT DEFAULT 'UNVERIFIED',evidence_json TEXT);
