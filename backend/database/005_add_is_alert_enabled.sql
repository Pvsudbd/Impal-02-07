-- Migration 005: Add is_alert_enabled column for Schedule (agenda) & Team Meetings (meeting_schedule)
-- Run as PostgreSQL table owner (e.g. postgres) in pgAdmin / psql:
--   psql -U postgres -d db_manajemen_tugas -f backend/database/005_add_is_alert_enabled.sql

ALTER TABLE agenda
ADD COLUMN IF NOT EXISTS is_alert_enabled BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE meeting_schedule
ADD COLUMN IF NOT EXISTS is_alert_enabled BOOLEAN NOT NULL DEFAULT TRUE;
