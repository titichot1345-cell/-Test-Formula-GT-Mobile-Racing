-- 02_seasons.sql
-- Seasons
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS seasons(season_id INTEGER PRIMARY KEY,season_year INTEGER UNIQUE NOT NULL,season_status TEXT,regulation_version TEXT,scheduled_races INTEGER,completed_races INTEGER,points_system TEXT,source_status TEXT DEFAULT 'MISSING');
