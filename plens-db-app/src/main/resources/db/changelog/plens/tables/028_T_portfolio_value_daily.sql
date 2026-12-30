SET search_path TO plens;

-- Daily portfolio value snapshot, computed after EOD close; drives the value chart and XIRR history.
CREATE TABLE portfolio_value_daily (
  portfolio_id     uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  value_date       date NOT NULL,
  market_value     numeric(18,2) NOT NULL,
  invested_amount  numeric(18,2) NOT NULL,
  net_flow         numeric(18,2) NOT NULL DEFAULT 0,  -- buys − sells that day, for time-weighted return
  PRIMARY KEY (portfolio_id, value_date)
);
