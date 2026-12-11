-- 01_data_provenance.sql
-- Data provenance and quality
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS data_sources(source_id INTEGER PRIMARY KEY,source_name TEXT UNIQUE NOT NULL,base_url TEXT NOT NULL,source_type TEXT,coverage_start_year INTEGER,coverage_end_year INTEGER,terms_url TEXT,notes TEXT);
CREATE TABLE IF NOT EXISTS raw_source_records(raw_record_id INTEGER PRIMARY KEY,source_id INTEGER NOT NULL REFERENCES data_sources,entity_type TEXT NOT NULL,source_record_id TEXT,source_url TEXT NOT NULL,retrieved_at_utc TEXT NOT NULL,payload_json TEXT NOT NULL,payload_sha256 TEXT,verification_status TEXT NOT NULL CHECK(verification_status IN('VERIFIED','PARTIALLY_VERIFIED','UNVERIFIED','MISSING','DERIVED','SIMULATED')),UNIQUE(source_id,entity_type,source_record_id));
CREATE TABLE IF NOT EXISTS data_quality_issues(issue_id INTEGER PRIMARY KEY,entity_type TEXT NOT NULL,entity_key TEXT,issue_code TEXT NOT NULL,severity TEXT NOT NULL,description TEXT NOT NULL,detected_at_utc TEXT NOT NULL,resolved_at_utc TEXT,resolution_notes TEXT);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_raw_source_entity ON raw_source_records(entity_type,source_record_id);
