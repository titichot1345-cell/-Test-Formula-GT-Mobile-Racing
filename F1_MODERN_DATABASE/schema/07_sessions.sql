-- 07_sessions.sql
-- Sessions
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS sessions(session_id TEXT PRIMARY KEY,race_id INTEGER REFERENCES races,session_name TEXT NOT NULL,session_type TEXT,session_number INTEGER,scheduled_start_utc TEXT,actual_start_utc TEXT,actual_end_utc TEXT,session_status TEXT,source_status TEXT DEFAULT 'MISSING');
