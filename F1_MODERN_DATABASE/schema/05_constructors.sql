-- 05_constructors.sql
-- Constructors
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS constructors(constructor_id TEXT PRIMARY KEY,constructor_name TEXT NOT NULL,nationality TEXT,source_status TEXT DEFAULT 'MISSING');
