SET search_path TO plens;

CREATE TABLE insight (
  insight_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  run_id          uuid NOT NULL REFERENCES deep_lens_run(deep_lens_run_id) ON DELETE CASCADE,
  portfolio_id    uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  category        text NOT NULL CHECK (category IN ('TAX','GAIN','THEME')),
  insight_type    text NOT NULL CHECK (insight_type IN (
                    'TAX_LOSS_HARVEST','TURNS_LONG_TERM_SOON','LTCG_EXEMPTION_UNUSED',
                    'UNDERPERFORMER','FUND_OVERLAP','FEE_COST','THEME_UNDERWEIGHT','THEME_OVERWEIGHT','CONCENTRATION')),
  fingerprint     text NOT NULL,                      -- stable key across runs, so "new" can be detected (FR-4.6)
  title           text NOT NULL,
  detail          text NOT NULL,
  why_text        text NOT NULL,
  why_source      text NOT NULL CHECK (why_source IN ('MODEL','TEMPLATE')),
  metrics         jsonb NOT NULL,                     -- every figure, computed by the rules engine (FR-7.7)
  impact_amount   numeric(18,2),                      -- ₹ saving or cost, for ranking
  rank            int NOT NULL,
  is_new          boolean NOT NULL DEFAULT true,      -- fingerprint not in previous run
  first_seen_at   timestamptz NOT NULL DEFAULT now(),
  opened_at       timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_insight_run ON insight (run_id, rank);

CREATE INDEX ix_insight_portfolio_type ON insight (portfolio_id, insight_type);
