-- Migration 004: Add granular per-action permissions JSONB column for group_member
-- Run as PostgreSQL table owner (e.g. postgres) in pgAdmin / psql:
--   psql -U postgres -d db_manajemen_tugas -f backend/database/004_add_group_member_permissions.sql

ALTER TABLE group_member
ADD COLUMN IF NOT EXISTS permissions JSONB NOT NULL DEFAULT '{"tasks_create": true, "tasks_edit": true, "tasks_delete": true, "tasks_assign": true, "milestones_create": true, "milestones_edit": true, "milestones_delete": true, "meetings_create": true, "meetings_edit": true, "meetings_delete": true, "members_kick": false, "members_permissions": false}'::jsonb;

UPDATE group_member
SET permissions = '{"tasks_create": true, "tasks_edit": true, "tasks_delete": true, "tasks_assign": true, "milestones_create": true, "milestones_edit": true, "milestones_delete": true, "meetings_create": true, "meetings_edit": true, "meetings_delete": true, "members_kick": true, "members_permissions": true}'::jsonb
WHERE UPPER(COALESCE(role, '')) = 'LEADER';
