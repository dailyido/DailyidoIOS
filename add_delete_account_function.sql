-- =====================================================
-- Daily I Do - Delete Account
-- Run this in Supabase SQL Editor (Database > SQL Editor)
-- =====================================================
--
-- Settings > Delete Account calls this function with the
-- user's id. It removes every row the app stores for that
-- user, then the user row itself.
--
-- SECURITY DEFINER so it can delete from tables whose RLS
-- doesn't allow DELETE from the anon key (users,
-- wedding_timelines, analytics_events), without opening
-- those tables up to deletes in general.
--
-- Safe to re-run.
-- =====================================================

CREATE OR REPLACE FUNCTION delete_user_account(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    DELETE FROM user_checklist      WHERE user_id::text = p_user_id::text;
    DELETE FROM user_favorites      WHERE user_id::text = p_user_id::text;
    DELETE FROM user_fun_tips_shown WHERE user_id::text = p_user_id::text;
    DELETE FROM user_todos          WHERE user_id::text = p_user_id::text;
    DELETE FROM wedding_timelines   WHERE user_id::text = p_user_id::text;
    DELETE FROM analytics_events    WHERE user_id::text = p_user_id::text;
    DELETE FROM users               WHERE id::text      = p_user_id::text;
END;
$$;

REVOKE ALL ON FUNCTION delete_user_account(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION delete_user_account(uuid) TO anon, authenticated;

-- =====================================================
-- Verify (should return one row):
-- SELECT proname FROM pg_proc WHERE proname = 'delete_user_account';
-- =====================================================
