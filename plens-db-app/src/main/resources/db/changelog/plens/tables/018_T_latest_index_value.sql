SET search_path TO plens;

CREATE TABLE latest_index_value (
  index_id    uuid PRIMARY KEY REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  value       numeric(20,6) NOT NULL,
  prev_close  numeric(20,6),
  as_of       timestamptz NOT NULL
);
