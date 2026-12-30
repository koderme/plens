SET search_path TO plens;

-- Fixed-deposit and bond terms (FR-3.8). Value is computed from these, not from a price feed.
CREATE TABLE fixed_income_detail (
  holding_id         uuid PRIMARY KEY REFERENCES holding(holding_id) ON DELETE CASCADE,
  issuer             text NOT NULL,
  principal          numeric(18,2) NOT NULL,
  rate_pct           numeric(6,3) NOT NULL,
  compounding        text NOT NULL CHECK (compounding IN ('SIMPLE','MONTHLY','QUARTERLY','HALF_YEARLY','YEARLY','CUMULATIVE')),
  payout             text NOT NULL CHECK (payout IN ('CUMULATIVE','MONTHLY','QUARTERLY','YEARLY')),
  start_date         date NOT NULL,
  maturity_date      date NOT NULL,
  CHECK (maturity_date > start_date)
);

CREATE INDEX ix_fi_maturity ON fixed_income_detail (maturity_date);
