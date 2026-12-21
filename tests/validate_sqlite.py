"""Validate independent master/modular schemas with local Python SQLite."""
from pathlib import Path
import sqlite3

ROOT = Path(__file__).resolve().parents[1] / "F1_MODERN_DATABASE"


def run_statements(connection, text):
    buffer = ""
    for line in text.splitlines(keepends=True):
        buffer += line
        if sqlite3.complete_statement(buffer):
            cursor = connection.execute(buffer)
            if cursor.description:
                yield from cursor.fetchall()
            buffer = ""


def validate():
    schemas = ROOT / "schema"
    master = sqlite3.connect(":memory:")
    modular = sqlite3.connect(":memory:")
    master.executescript((schemas / "00_complete_schema.sql").read_text())
    for path in sorted(schemas.glob("[0-9][0-9]_*.sql")):
        if not path.name.startswith("00_"):
            modular.executescript(path.read_text())
    query = """SELECT type, name, tbl_name, sql FROM sqlite_master
               WHERE type IN ('table','index') AND name NOT LIKE 'sqlite_%'
               ORDER BY type,name"""
    assert master.execute(query).fetchall() == modular.execute(query).fetchall()
    for db in (master, modular):
        rows = list(run_statements(db, (ROOT / "tests/01_schema_query_index_tests.sql").read_text()))
        checks = {row[0] for row in rows if isinstance(row[0], str) and row[0].startswith("ASSERT ")}
        for name in ("race_join", "result_join", "lap_telemetry", "safe_status_defaults", "explicit_index_count"):
            assert f"ASSERT {name}=PASS" in checks, checks
        assert not any("FAIL" in c for c in checks)
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
        assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
        for path in sorted((ROOT / "tests").glob("0[234]*.sql")):
            try:
                db.executescript(path.read_text())
            except sqlite3.IntegrityError as exc:
                assert "FOREIGN KEY constraint failed" in str(exc), exc
                db.rollback()
            else:
                raise AssertionError(f"{path.name} unexpectedly accepted invalid foreign key")
        db.close()
    print("SQLite independent schema, query, index, provenance and FK checks passed")


if __name__ == "__main__":
    validate()
