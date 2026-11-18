-- =====================================================
-- Daily I Do - users.wedding_venue
-- Run this in Supabase SQL Editor (Database > SQL Editor)
-- =====================================================
--
-- The app sends wedding_venue with the user profile, but the
-- users table never got the column, so saving any user who
-- entered a venue fails with PGRST204 ("Could not find the
-- 'wedding_venue' column of 'users'").
--
-- Safe to re-run.
-- =====================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS wedding_venue text;

-- Refresh PostgREST's schema cache so the API sees it right away
NOTIFY pgrst, 'reload schema';
