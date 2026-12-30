SET search_path TO plens;

CREATE TABLE advisor_profile (
  user_id              uuid PRIMARY KEY REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  firm_name            text        NOT NULL,
  ria_number           text        NOT NULL,          -- SEBI format INA000000000
  verification_status  text        NOT NULL DEFAULT 'PENDING' CHECK (verification_status IN ('PENDING','VERIFIED','REJECTED','SUSPENDED')),
  verified_by          uuid REFERENCES app_user(app_user_id),
  verified_at          timestamptz,
  rejection_reason     text,
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ck_ria_format CHECK (ria_number ~ '^INA[0-9]{9}$')
);

CREATE UNIQUE INDEX ux_advisor_ria ON advisor_profile (ria_number) WHERE verification_status <> 'REJECTED';

CREATE INDEX ix_advisor_pending ON advisor_profile (created_at) WHERE verification_status = 'PENDING';

CREATE TRIGGER trg_advisor_profile_updated BEFORE UPDATE ON advisor_profile FOR EACH ROW EXECUTE FUNCTION set_updated_at();
