# SQLite regression test suite

The suite tests both schema installation paths:

- `schema/00_complete_schema.sql` (master schema)
- `schema/01_*.sql` through `schema/16_*.sql` (modular schema in numeric order)

CI compares the resulting SQLite schema objects and fails if the master and modular definitions drift.

## Test coverage

- Expected JOIN/query results are asserted, not merely printed.
- Foreign keys are checked for clean data and for rejection of invalid season, winner-driver and fastest-lap-driver references.
- All seven explicitly named indexes are forced with `INDEXED BY` to prove they exist and are usable.
- Lap lookup relies on the existing `UNIQUE(session_id, driver_id, lap_number)` autoindex. A duplicate named index was removed to avoid redundant write and storage cost.
- Data-status defaults are checked: race and qualifying results default to `MISSING`; telemetry, positions and race-control events default to `UNVERIFIED`. No unreviewed row silently becomes `VERIFIED`.
- `PRAGMA foreign_key_check` and `PRAGMA integrity_check` run on both schema builds.

## Run locally

From repository root:

```sh
sqlite3 -bail master_test.db < F1_MODERN_DATABASE/schema/00_complete_schema.sql
sqlite3 -bail master_test.db < F1_MODERN_DATABASE/tests/01_schema_query_index_tests.sql
sqlite3 -bail master_test.db 'PRAGMA foreign_key_check; PRAGMA integrity_check;'
```

To test the modular installation:

```sh
for file in F1_MODERN_DATABASE/schema/[0-9][0-9]_*.sql; do
  sqlite3 -bail modular_test.db < "$file"
done
sqlite3 -bail modular_test.db < F1_MODERN_DATABASE/tests/01_schema_query_index_tests.sql
```

Run each negative Foreign Key test separately. Each must exit non-zero and include the exact text `FOREIGN KEY constraint failed`.

## Important limitations

- All fixtures are synthetic and rolled back.
- These checks do not import Jolpica/OpenF1 data and do not verify any real race result.
- Passing this suite does not mean the production `.db` has been generated or that 2023 records are `VERIFIED`.
- Apply either the master schema or modular files, never both to the same database.
