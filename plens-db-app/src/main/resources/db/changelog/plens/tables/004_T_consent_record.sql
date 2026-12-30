SET search_path TO plens;

CREATE TABLE consent_record (
  consent_record_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  purpose         text        NOT NULL CHECK (purpose IN ('DATA_PROCESSING','TERMS','MARKETING','SMS','WHATSAPP')),
  policy_version  text        NOT NULL,
  granted_at      timestamptz NOT NULL DEFAULT now(),
  withdrawn_at    timestamptz,
  ip_address      inet
);

CREATE INDEX ix_consent_user ON consent_record (user_id, purpose);
