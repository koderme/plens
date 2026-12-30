SET search_path TO plens;

CREATE TABLE index_constituent (
  index_id       uuid NOT NULL REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  as_of          date NOT NULL,
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id),
  weight_pct     numeric(7,4) NOT NULL,
  PRIMARY KEY (index_id, as_of, instrument_id)
);
