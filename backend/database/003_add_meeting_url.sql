-- Migration 003: Add dedicated meeting_url column for Schedule & Team Meetings
-- Run as PostgreSQL table owner (e.g. postgres) in pgAdmin / psql:
--   psql -U postgres -d db_manajemen_tugas -f backend/database/003_add_meeting_url.sql

ALTER TABLE agenda ADD COLUMN IF NOT EXISTS meeting_url VARCHAR(255);
ALTER TABLE meeting_schedule ADD COLUMN IF NOT EXISTS meeting_url VARCHAR(255);
