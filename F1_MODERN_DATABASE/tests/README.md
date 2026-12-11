# SQLite test suite

These tests validate the schema behavior. They do not create or populate the production database.

## 1. Create a disposable test database

From the repository root, using the SQLite CLI:

```sh
sqlite3 f1_schema_test.db
```

Then, inside SQLite:

```sql
.read F1_MODERN_DATABASE/schema/00_complete_schema.sql
.read F1_MODERN_DATABASE/tests/01_schema_query_index_tests.sql
```

The first test script inserts only synthetic rows under IDs beginning with `99001`, runs joins and query-plan checks, checks foreign-key integrity, and rolls back all fixtures.

## 2. Test that invalid foreign keys are rejected

Run this separately. A non-zero exit / `FOREIGN KEY constraint failed` is the expected result:

```sh
sqlite3 f1_schema_test.db < F1_MODERN_DATABASE/tests/02_foreign_key_rejection_test.sql
```

If the insert unexpectedly succeeds, verify that `PRAGMA foreign_keys;` returns `1` on that same connection.

## 3. Integrity and index checks

```sql
PRAGMA foreign_key_check; -- expected: zero rows
PRAGMA integrity_check;   -- expected: ok
PRAGMA index_list('race_results');
PRAGMA index_list('lap_times');
PRAGMA index_list('car_telemetry');
```

The query-plan tests use `EXPLAIN QUERY PLAN`. On a tiny synthetic fixture SQLite may choose a table scan instead of an index; this is not by itself an index failure. Confirm index existence with `sqlite_master` / `PRAGMA index_list`, and evaluate plan selection with representative production-sized data.

## Important limitations

- Test fixtures are synthetic and are rolled back.
- No official or community F1 race data is imported by these scripts.
- Passing these tests does not mean the final `.db` file has been generated or that the 2023 Bahrain GP import has been verified.
- Apply either the complete master schema (`schema/00_complete_schema.sql`) or the modular schema files in numeric order, never both.
