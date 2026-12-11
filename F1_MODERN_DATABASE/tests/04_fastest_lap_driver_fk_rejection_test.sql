-- Negative test: the fastest-lap driver must reference an existing driver.
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO seasons(season_id, season_year, season_status) VALUES (99993, 2097, 'TEST');
INSERT INTO races(race_id, season_id, round, race_name, fastest_lap_driver_id)
VALUES (999997, 99993, 1, 'Invalid Fastest Lap FK Test', 'NO-SUCH-FASTEST-LAP-DRIVER');
