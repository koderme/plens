SET search_path TO plens;

-- Refresh tokens rotate on every use; reuse of a revoked token revokes the whole family (FR-1.4).
CREATE TABLE refresh_token (
  refresh_token_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  family_id        uuid        NOT NULL,
  token_hash       text        NOT NULL UNIQUE,       -- SHA-256 of the opaque token
  keep_signed_in   boolean     NOT NULL DEFAULT false,
  device_label     text,
  ip_address       inet,
  user_agent       text,
  issued_at        timestamptz NOT NULL DEFAULT now(),
  expires_at       timestamptz NOT NULL,
  revoked_at       timestamptz,
  revoked_reason   text CHECK (revoked_reason IN ('ROTATED','SIGN_OUT','SIGN_OUT_ALL','REUSE_DETECTED','PASSWORD_CHANGED','ADMIN')),
  replaced_by_id   uuid REFERENCES refresh_token(refresh_token_id)
);

CREATE INDEX ix_refresh_token_user ON refresh_token (user_id) WHERE revoked_at IS NULL;

CREATE INDEX ix_refresh_token_family ON refresh_token (family_id);
