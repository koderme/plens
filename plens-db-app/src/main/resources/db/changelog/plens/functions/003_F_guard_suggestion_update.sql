SET search_path TO plens;

-- Suggestions are audit records: content can never change, and the status may
-- move only once, from WAITING to an answer or EXPIRED (FR-11.6, NFR-13).
CREATE OR REPLACE FUNCTION guard_suggestion_update() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.status <> 'WAITING' THEN
    RAISE EXCEPTION 'suggestion % is already %', OLD.suggestion_id, OLD.status USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF (NEW.link_id, NEW.advisor_id, NEW.investor_id, NEW.portfolio_id, NEW.advisor_ria_number,
      NEW.advisor_firm_name, NEW.title, NEW.reasoning, NEW.holding_refs, NEW.sent_at, NEW.expires_at)
     IS DISTINCT FROM
     (OLD.link_id, OLD.advisor_id, OLD.investor_id, OLD.portfolio_id, OLD.advisor_ria_number,
      OLD.advisor_firm_name, OLD.title, OLD.reasoning, OLD.holding_refs, OLD.sent_at, OLD.expires_at) THEN
    RAISE EXCEPTION 'suggestion content cannot be edited' USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN NEW;
END $$;
