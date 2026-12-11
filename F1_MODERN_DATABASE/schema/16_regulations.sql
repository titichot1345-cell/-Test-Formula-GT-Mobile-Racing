-- 16_regulations.sql
-- Regulations
-- Apply in numeric order using SQLite.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS regulations(regulation_id INTEGER PRIMARY KEY,season_id INTEGER REFERENCES seasons,regulation_category TEXT NOT NULL,document_title TEXT,document_version TEXT,publication_date TEXT,effective_from TEXT,effective_to TEXT,source_url TEXT NOT NULL,notes TEXT,source_status TEXT DEFAULT 'MISSING',UNIQUE(season_id,regulation_category,document_version));
