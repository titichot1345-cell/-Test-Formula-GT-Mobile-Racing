-- Negative test: expected to fail specifically with FOREIGN KEY constraint failed.
-- The CI workflow verifies the exact SQLite error text (not just any non-zero exit code).
PRAGMA foreign_keys = ON;

INSERT INTO races(race_id, season_id, round, race_name)
VALUES (999999, 999999, 1, 'Orphan Season FK Test');
