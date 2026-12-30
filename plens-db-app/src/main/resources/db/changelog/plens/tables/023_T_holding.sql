SET search_path TO plens;

CREATE TABLE holding (
  holding_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id     uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  instrument_id    uuid NOT NULL REFERENCES instrument(instrument_id),
  folio_or_account text,                              -- MF folio or demat account (masked); '' when unknown
  quantity         numeric(24,8) NOT NULL CHECK (quantity >= 0),
  avg_cost         numeric(20,6) NOT NULL CHECK (avg_cost >= 0),
  invested_amount  numeric(18,2) NOT NULL,
  first_acquired   date,
  cost_basis       text NOT NULL DEFAULT 'STATEMENT' CHECK (cost_basis IN ('LOTS','STATEMENT','MANUAL')),
  source           text NOT NULL CHECK (source IN ('IMPORT','MANUAL')),
  last_upload_id   uuid,                              -- FK added after upload table
  last_statement_date date,
  closed_at        timestamptz,                       -- quantity reached 0
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (portfolio_id, instrument_id, folio_or_account)
);

CREATE INDEX ix_holding_portfolio ON holding (portfolio_id) WHERE closed_at IS NULL;

CREATE TRIGGER trg_holding_updated BEFORE UPDATE ON holding FOR EACH ROW EXECUTE FUNCTION set_updated_at();
