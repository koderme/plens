SET search_path TO plens;

CREATE TABLE goal (
  goal_id      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id   uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  name           text NOT NULL,
  target_amount  numeric(18,2) NOT NULL CHECK (target_amount > 0),
  target_year    int NOT NULL CHECK (target_year BETWEEN 2026 AND 2100),
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_goal_portfolio ON goal (portfolio_id);

CREATE TRIGGER trg_goal_updated BEFORE UPDATE ON goal FOR EACH ROW EXECUTE FUNCTION set_updated_at();
