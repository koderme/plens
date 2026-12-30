SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 4. Portfolios, holdings, transactions, lots                 (FR-3.x)
-- -----------------------------------------------------------------------------

-- Release 1 has exactly one portfolio per investor; the table exists so that
-- the API is portfolio-scoped and multiple portfolios can come later.
CREATE TABLE portfolio (
  portfolio_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id    uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  name        text NOT NULL DEFAULT 'My portfolio',
  is_default  boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX ux_portfolio_default ON portfolio (owner_id) WHERE is_default;

CREATE TRIGGER trg_portfolio_updated BEFORE UPDATE ON portfolio FOR EACH ROW EXECUTE FUNCTION set_updated_at();
