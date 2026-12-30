SET search_path TO plens;

CREATE TABLE index_value (
  index_id    uuid NOT NULL REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  value_date  date NOT NULL,
  close       numeric(20,6) NOT NULL,
  PRIMARY KEY (index_id, value_date)
);
