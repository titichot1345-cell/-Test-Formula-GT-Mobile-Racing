# Ordered SQL schema modules (01–16)

Apply files **01 through 16 in numeric order** to a fresh SQLite database. The order creates referenced parent tables before dependent tables.

| File | Domain | Tables |
|---|---|---|
| `01_data_provenance.sql` | Data provenance and quality | `data_sources`, `raw_source_records`, `data_quality_issues` |
| `02_seasons.sql` | Seasons | `seasons` |
| `03_circuits.sql` | Circuits | `circuits` |
| `04_drivers.sql` | Drivers | `drivers` |
| `05_constructors.sql` | Constructors | `constructors` |
| `06_race_calendar_and_entries.sql` | Race calendar and season entries | `races`, `season_entries` |
| `07_sessions.sql` | Sessions | `sessions` |
| `08_race_results.sql` | Race results | `race_results` |
| `09_qualifying_results.sql` | Qualifying results | `qualifying_results` |
| `10_laps_and_sectors.sql` | Lap times and sectors | `lap_times`, `lap_sectors` |
| `11_overtaking_events.sql` | Overtaking events | `overtaking_events` |
| `12_telemetry_positions_intervals.sql` | Telemetry, positions and timing intervals | `car_telemetry`, `car_positions`, `timing_intervals` |
| `13_tyres_and_stints.sql` | Tyre compounds and stints | `tyre_compounds`, `tyre_stints` |
| `14_pit_stops.sql` | Pit stops | `pit_stops` |
| `15_weather_and_race_control.sql` | Weather, race control and penalties | `weather_samples`, `race_control_events`, `penalties` |
| `16_regulations.sql` | Regulations | `regulations` |

## Compatibility master
`00_complete_schema.sql` remains the single-file compatibility schema. For modular installs, use only files 01–16; do not apply both paths to the same database.

## Notes
- Schema only; no race data is imported by these files.
- NULL means unknown/missing, not zero.
- Preserve source payloads in `raw_source_records` before normalization.
- Keep verified, unverified, derived and simulated data distinguishable.
