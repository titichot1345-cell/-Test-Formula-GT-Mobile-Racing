-- Negative test: a race winner must reference an existing driver.
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO seasons(season_id, season_year, season_status) VALUES (99992, 2098, 'TEST');
INSERT INTO races(race_id, season_id, round, race_name, winner_driver_id)
VALUES (999998, 99992, 1, 'Invalid Winner FK Test', 'NO-SUCH-WINNER');
