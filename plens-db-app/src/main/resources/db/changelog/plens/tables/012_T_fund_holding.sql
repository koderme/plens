SET search_path TO plens;

-- Monthly MF portfolio disclosures, for fund overlap (FR-5.6) and look-through sector/theme.
CREATE TABLE fund_holding (
  fund_id        uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  as_of          date NOT NULL,
  stock_id       uuid NOT NULL REFERENCES instrument(instrument_id),
  weight_pct     numeric(7,4) NOT NULL,
  PRIMARY KEY (fund_id, as_of, stock_id)
);
