-- Negative test: expected to FAIL with a FOREIGN KEY constraint error.
-- Run separately against a disposable database after applying schema/00_complete_schema.sql.
PRAGMA foreign_keys = ON;

-- No season with this ID is inserted. SQLite must reject the orphan race.
INSERT INTO races(race_id, season_id, round, race_name)
VALUES (999999, 999999, 1, 'Orphan FK Test');

-- Expected behavior: the INSERT above is rejected with:
-- FOREIGN KEY constraint failed
-- If it succeeds, check that the connection has foreign_keys enabled:
-- PRAGMA foreign_keys;  -- must return 1
