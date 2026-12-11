# F1 Modern Database 2018–2026

SQLite-first relational schema. Apply schema/00_complete_schema.sql. Timestamps are ISO-8601 UTC; durations are integer milliseconds. NULL means missing, never replace missing with zero. Store provider payloads in raw_source_records before normalization. Data states: VERIFIED, PARTIALLY_VERIFIED, UNVERIFIED, MISSING, DERIVED, SIMULATED.

## Sources
- F1DB: https://github.com/f1db/f1db — historical seasons, circuits, drivers, constructors, results, qualifying, grids, fastest laps, pit stops; upstream releases include structured data.
- Jolpica: https://github.com/jolpica/jolpica-f1 — Ergast-compatible results, qualifying, lap times, pit stops, standings.
- OpenF1: https://openf1.org/docs/ — sessions, car data, positions, intervals, laps, stints, pit, weather and race control; historical coverage from 2023; independent/unofficial.
- FIA: https://www.fia.com/regulations/formula-1-regulations — version regulations by season and effective date.
- Formula 1: https://www.formula1.com/ — cross-checks.

## Limitations
This foundation does not assert that 2018–2026 records have been imported. OpenF1 cannot fill telemetry before 2023. Final classifications alone cannot prove on-track overtakes. Tyre degradation and temperatures require measured data or a documented derivation. Check current-season completeness at retrieval time.