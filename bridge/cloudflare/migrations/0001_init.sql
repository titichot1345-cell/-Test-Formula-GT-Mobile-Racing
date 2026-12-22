PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS devices (
    device_id TEXT PRIMARY KEY CHECK (device_id IN ('chromebook', 'android')),
    project_name TEXT NOT NULL,
    godot_version TEXT NOT NULL,
    last_seen_ms INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_devices_last_seen
    ON devices(last_seen_ms);

CREATE TABLE IF NOT EXISTS commands (
    id TEXT PRIMARY KEY,
    device_id TEXT NOT NULL CHECK (device_id IN ('chromebook', 'android')),
    command_name TEXT NOT NULL CHECK (
        command_name IN ('ping', 'get_project_info', 'get_active_scene')
    ),
    status TEXT NOT NULL CHECK (
        status IN ('pending', 'dispatched', 'completed', 'expired', 'failed')
    ),
    created_at_ms INTEGER NOT NULL,
    expires_at_ms INTEGER NOT NULL,
    dispatched_at_ms INTEGER,
    completed_at_ms INTEGER,
    result_json TEXT,
    error_code TEXT
);

CREATE INDEX IF NOT EXISTS idx_commands_device_queue
    ON commands(device_id, status, created_at_ms);

CREATE INDEX IF NOT EXISTS idx_commands_expiry
    ON commands(expires_at_ms);
