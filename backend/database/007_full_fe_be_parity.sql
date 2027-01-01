-- Migration 007: Full Frontend-Backend Feature Parity
-- Safe & idempotent migration for db_manajemen_tugas

-- 1. Course Grading Rubric Components (JSONB array per course)
ALTER TABLE course
ADD COLUMN IF NOT EXISTS rubric_components JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 2. Personal/College Task alert & rubric metadata
ALTER TABLE task
ADD COLUMN IF NOT EXISTS is_alert_enabled BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE task
ADD COLUMN IF NOT EXISTS rubric_course_id VARCHAR(36) NULL;

ALTER TABLE task
ADD COLUMN IF NOT EXISTS rubric_component_id VARCHAR(64) NULL;

ALTER TABLE task
ADD COLUMN IF NOT EXISTS rubric_component_name VARCHAR(100) NULL;

-- 3. Group Task alert & rubric metadata
ALTER TABLE group_task
ADD COLUMN IF NOT EXISTS is_alert_enabled BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE group_task
ADD COLUMN IF NOT EXISTS rubric_component_id VARCHAR(64) NULL;

ALTER TABLE group_task
ADD COLUMN IF NOT EXISTS rubric_component_name VARCHAR(100) NULL;

-- 4. Agenda repeat flag
ALTER TABLE agenda
ADD COLUMN IF NOT EXISTS is_repeat BOOLEAN NOT NULL DEFAULT FALSE;

-- 5. Extended User Profile fields (phone, bio, avatar_url)
ALTER TABLE users
ADD COLUMN IF NOT EXISTS phone VARCHAR(30) NULL;

ALTER TABLE users
ADD COLUMN IF NOT EXISTS bio TEXT NULL;

ALTER TABLE users
ADD COLUMN IF NOT EXISTS avatar_url TEXT NULL;

-- 6. Team-scoped Custom Tags
CREATE TABLE IF NOT EXISTS group_tags (
  id_tag VARCHAR(36) PRIMARY KEY,
  id_group VARCHAR(36) NOT NULL,
  label VARCHAR(24) NOT NULL,
  background_color BIGINT NOT NULL,
  text_color BIGINT NOT NULL,
  created_by VARCHAR(36) NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_group_tags_group ON group_tags (id_group);
CREATE UNIQUE INDEX IF NOT EXISTS uq_group_tags_group_label ON group_tags (id_group, LOWER(label));

-- 7. Password Reset OTPs for Forgot Password / Verify OTP / Reset Password
CREATE TABLE IF NOT EXISTS password_reset_otps (
  id_otp VARCHAR(36) PRIMARY KEY,
  id_user VARCHAR(36) NOT NULL,
  destination VARCHAR(120) NOT NULL,
  channel VARCHAR(16) NOT NULL DEFAULT 'email',
  otp_hash VARCHAR(255) NOT NULL,
  reset_token_hash VARCHAR(255) NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
  verified_at TIMESTAMP WITH TIME ZONE NULL,
  used_at TIMESTAMP WITH TIME ZONE NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_password_reset_otps_dest ON password_reset_otps (LOWER(destination), created_at DESC);
