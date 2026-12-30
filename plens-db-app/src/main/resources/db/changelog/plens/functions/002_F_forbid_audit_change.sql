SET search_path TO plens;

-- Blocks UPDATE and DELETE on audit tables (NFR-13, COMP-4).
-- The 5-year retention purge is the only exception: it must run as a member of
-- role pl_audit_purge AND set portfolio_lens.allow_audit_purge = 'on' in its
-- session. Any user can set the session setting, so the role check is what
-- actually guards it.
CREATE OR REPLACE FUNCTION forbid_audit_change() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE'
     AND current_setting('portfolio_lens.allow_audit_purge', true) = 'on'
     AND EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pl_audit_purge')
     AND pg_has_role(current_user, 'pl_audit_purge', 'MEMBER') THEN
    RETURN OLD;
  END IF;
  RAISE EXCEPTION '% on % is not allowed: audit records cannot be edited', TG_OP, TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;
