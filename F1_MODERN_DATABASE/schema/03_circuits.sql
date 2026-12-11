-- 03_circuits.sql
-- Circuits
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS circuits(circuit_id TEXT PRIMARY KEY,circuit_name TEXT NOT NULL,country TEXT,city TEXT,latitude REAL,longitude REAL,track_length_km REAL,corner_count INTEGER,circuit_type TEXT,layout_url TEXT,elevation_m REAL,surface_characteristics TEXT,overtaking_characteristics TEXT,drs_zones_json TEXT,source_status TEXT DEFAULT 'MISSING');
