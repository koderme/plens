SET search_path TO plens;

-- Single-use tokens sent by email: verification, password reset, account claim.
CREATE TABLE one_time_token (
  one_time_token_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  purpose     text        NOT NULL CHECK (purpose IN ('EMAIL_VERIFY','PASSWORD_RESET','ACCOUNT_CLAIM')),
  token_hash  text        NOT NULL UNIQUE,
  expires_at  timestamptz NOT NULL,                  -- reset: 30 min (FR-1.5); claim: 7 days
  used_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_one_time_token_user ON one_time_token (user_id, purpose);
