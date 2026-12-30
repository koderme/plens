SET search_path TO plens;

-- Buy lots, consumed FIFO by sells. Rebuilt from txn whenever a holding's transactions change.
CREATE TABLE tax_lot (
  tax_lot_id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  holding_id         uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  buy_txn_id         uuid REFERENCES txn(txn_id) ON DELETE CASCADE,
  acquired_date      date NOT NULL,
  quantity_original  numeric(24,8) NOT NULL,
  quantity_open      numeric(24,8) NOT NULL CHECK (quantity_open >= 0),
  cost_per_unit      numeric(20,6) NOT NULL,
  fmv_31jan2018      numeric(20,6),                   -- grandfathering for equity bought before 1 Feb 2018
  long_term_on       date NOT NULL                    -- date the lot turns long-term under the active rule set
);

CREATE INDEX ix_lot_holding_open ON tax_lot (holding_id) WHERE quantity_open > 0;

CREATE INDEX ix_lot_long_term_on ON tax_lot (long_term_on) WHERE quantity_open > 0;
