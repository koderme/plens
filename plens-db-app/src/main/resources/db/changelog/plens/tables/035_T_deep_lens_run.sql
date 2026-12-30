SET search_path TO plens;

CREATE TABLE deep_lens_run (
  deep_lens_run_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id      uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  mode              text NOT NULL DEFAULT 'BASIC' CHECK (mode IN ('BASIC','ADVANCED')),
  trigger_type      text NOT NULL CHECK (trigger_type IN ('IMPORT','NIGHTLY','USER','ADVISOR')),
  triggered_by      uuid REFERENCES app_user(app_user_id),
  tax_rule_set_id   uuid NOT NULL REFERENCES tax_rule_set(tax_rule_set_id),
  status            text NOT NULL DEFAULT 'QUEUED' CHECK (status IN ('QUEUED','RUNNING','SUCCEEDED','FAILED')),
  holdings_checked  int,
  summary           jsonb,      -- {possibleTaxSaving, taxActions, gainActions, themesBelowMarket}
  assumptions       jsonb,      -- tax rules stated to the user (FR-7.8)
  ai_provider       text,
  ai_fallback_used  boolean NOT NULL DEFAULT false,
  error_message     text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  started_at        timestamptz,
  finished_at       timestamptz
);

CREATE INDEX ix_dl_run_portfolio_recent ON deep_lens_run (portfolio_id, created_at DESC);
