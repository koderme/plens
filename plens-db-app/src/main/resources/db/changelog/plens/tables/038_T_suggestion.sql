SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 8. Advisor workspace: suggestions, notes, alerts            (FR-9.x, FR-11.x)
-- -----------------------------------------------------------------------------

CREATE TABLE suggestion (
  suggestion_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  link_id            uuid NOT NULL REFERENCES advisor_client_link(advisor_client_link_id),
  advisor_id         uuid NOT NULL REFERENCES app_user(app_user_id),
  investor_id        uuid NOT NULL REFERENCES app_user(app_user_id),
  portfolio_id       uuid NOT NULL REFERENCES portfolio(portfolio_id),
  insight_id         uuid REFERENCES insight(insight_id) ON DELETE SET NULL,
  advisor_ria_number text NOT NULL,                   -- snapshot at send time (FR-11.6)
  advisor_firm_name  text NOT NULL,
  title              text NOT NULL,
  reasoning          text NOT NULL,
  holding_refs       jsonb NOT NULL DEFAULT '[]',     -- [{holdingId, instrumentName}] snapshot
  status             text NOT NULL DEFAULT 'WAITING' CHECK (status IN ('WAITING','ACCEPTED','REJECTED','EXPIRED')),
  reply              text,
  sent_at            timestamptz NOT NULL DEFAULT now(),
  expires_at         timestamptz NOT NULL,            -- sent_at + 30 days default (FR-11.5)
  answered_at        timestamptz
);

CREATE INDEX ix_suggestion_investor ON suggestion (investor_id, status);

CREATE INDEX ix_suggestion_link ON suggestion (link_id, sent_at DESC);

CREATE INDEX ix_suggestion_expiry ON suggestion (expires_at) WHERE status = 'WAITING';

CREATE TRIGGER trg_suggestion_guard BEFORE UPDATE ON suggestion FOR EACH ROW EXECUTE FUNCTION guard_suggestion_update();

CREATE TRIGGER trg_suggestion_no_delete BEFORE DELETE ON suggestion FOR EACH ROW EXECUTE FUNCTION forbid_audit_change();
