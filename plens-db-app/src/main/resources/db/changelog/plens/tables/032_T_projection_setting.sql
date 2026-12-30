SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 6. Projections and goals                                    (FR-6.x)
-- -----------------------------------------------------------------------------

CREATE TABLE projection_setting (
  portfolio_id   uuid PRIMARY KEY REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  monthly_sip    numeric(18,2) NOT NULL DEFAULT 0 CHECK (monthly_sip >= 0),
  years_ahead    int NOT NULL DEFAULT 10 CHECK (years_ahead BETWEEN 1 AND 30),
  real_terms     boolean NOT NULL DEFAULT false,
  inflation_pct  numeric(5,2) NOT NULL DEFAULT 6.00,
  updated_at     timestamptz NOT NULL DEFAULT now()
);
