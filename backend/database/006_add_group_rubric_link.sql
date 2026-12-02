-- Migration 006: Add shared grading rubric link JSONB column to groups table
-- Run as PostgreSQL table owner (e.g. postgres) in pgAdmin / psql:
--   psql -U postgres -d db_manajemen_tugas -f backend/database/006_add_group_rubric_link.sql

ALTER TABLE "groups"
ADD COLUMN IF NOT EXISTS rubric_link JSONB NULL;
