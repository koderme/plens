SET search_path TO plens;

CREATE TABLE realised_gain (
  realised_gain_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id    uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  holding_id      uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  sell_txn_id     uuid NOT NULL REFERENCES txn(txn_id) ON DELETE CASCADE,
  lot_id          uuid REFERENCES tax_lot(tax_lot_id) ON DELETE SET NULL,
  quantity        numeric(24,8) NOT NULL,
  proceeds        numeric(18,2) NOT NULL,
  cost            numeric(18,2) NOT NULL,
  gain            numeric(18,2) NOT NULL,
  term            text NOT NULL CHECK (term IN ('SHORT','LONG','SLAB','FLAT')),
  financial_year  text NOT NULL CHECK (financial_year ~ '^[0-9]{4}-[0-9]{2}$')
);

CREATE INDEX ix_realised_fy ON realised_gain (portfolio_id, financial_year);
