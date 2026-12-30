SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 2. Advisor–client access                                    (FR-10.x, COMP-3)
-- -----------------------------------------------------------------------------

-- One row per advisor–client relationship attempt. History is kept: a removed
-- link stays REMOVED and a new invitation creates a new row.
CREATE TABLE advisor_client_link (
  advisor_client_link_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advisor_id        uuid        NOT NULL REFERENCES app_user(app_user_id),
  investor_id       uuid        REFERENCES app_user(app_user_id),      -- null while an email invite has no account yet
  initiated_by      text        NOT NULL CHECK (initiated_by IN ('ADVISOR_INVITE','ADVISOR_SETUP','INVESTOR_INVITE')),
  status            text        NOT NULL CHECK (status IN (
                       'INVITED',           -- advisor invited by email, client not yet responded
                       'AWAITING_CLAIM',    -- advisor set up the account, client has not claimed it
                       'PENDING_APPROVAL',  -- client has an account, request waiting for Approve/Decline
                       'ADVISOR_INVITED',   -- investor invited an advisor, advisor not yet accepted
                       'ACTIVE','DECLINED','REMOVED','EXPIRED','CANCELLED')),
  requested_level   text        CHECK (requested_level IN ('VIEW','MANAGE')),
  access_level      text        CHECK (access_level IN ('VIEW','MANAGE')),  -- set only by the investor (FR-10.3)
  invite_name       text,
  invite_email      citext,
  invite_mobile     text,
  invite_message    text,
  invite_token_hash text UNIQUE,
  invite_expires_at timestamptz,                               -- 7 days (FR-10.1)
  invite_sent_count int         NOT NULL DEFAULT 1,
  last_sent_at      timestamptz,
  approved_at       timestamptz,
  ended_at          timestamptz,
  ended_by          uuid REFERENCES app_user(app_user_id),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ck_active_has_level CHECK (status <> 'ACTIVE' OR (access_level IS NOT NULL AND investor_id IS NOT NULL AND approved_at IS NOT NULL))
);

-- At most one open or active link per advisor–investor pair.
CREATE UNIQUE INDEX ux_link_open_pair ON advisor_client_link (advisor_id, investor_id)
  WHERE investor_id IS NOT NULL AND status IN ('INVITED','AWAITING_CLAIM','PENDING_APPROVAL','ADVISOR_INVITED','ACTIVE');

CREATE INDEX ix_link_advisor ON advisor_client_link (advisor_id, status);

CREATE INDEX ix_link_investor ON advisor_client_link (investor_id, status);

CREATE INDEX ix_link_invite_email ON advisor_client_link (invite_email) WHERE investor_id IS NULL;

CREATE TRIGGER trg_link_updated BEFORE UPDATE ON advisor_client_link FOR EACH ROW EXECUTE FUNCTION set_updated_at();
