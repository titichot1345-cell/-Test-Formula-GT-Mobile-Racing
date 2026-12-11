-- 06_race_calendar_and_entries.sql
-- Race calendar and season entries
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS races(race_id INTEGER PRIMARY KEY,season_id INTEGER NOT NULL REFERENCES seasons,circuit_id TEXT REFERENCES circuits,round INTEGER NOT NULL,race_name TEXT NOT NULL,race_date TEXT,scheduled_laps INTEGER,completed_laps INTEGER,duration_ms INTEGER,race_status TEXT,weather_summary TEXT,winner_driver_id TEXT REFERENCES drivers(driver_id),fastest_lap_driver_id TEXT REFERENCES drivers(driver_id),safety_car_periods INTEGER,red_flag_periods INTEGER,UNIQUE(season_id,round));
CREATE TABLE IF NOT EXISTS season_entries(season_entry_id INTEGER PRIMARY KEY,season_id INTEGER REFERENCES seasons,driver_id TEXT REFERENCES drivers,constructor_id TEXT REFERENCES constructors,car_number INTEGER,valid_from_round INTEGER,valid_to_round INTEGER,UNIQUE(season_id,driver_id,constructor_id,valid_from_round));

-- Indexes
CREATE INDEX IF NOT EXISTS idx_races_season ON races(season_id,round);
