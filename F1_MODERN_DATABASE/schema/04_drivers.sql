-- 04_drivers.sql
-- Drivers
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS drivers(driver_id TEXT PRIMARY KEY,given_name TEXT,family_name TEXT,full_name TEXT NOT NULL,permanent_number INTEGER,code TEXT,nationality TEXT,date_of_birth TEXT,source_status TEXT DEFAULT 'MISSING');
