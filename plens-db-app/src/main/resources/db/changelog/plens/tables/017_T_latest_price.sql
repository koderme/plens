SET search_path TO plens;

-- Latest intraday price, overwritten every 15 minutes (FR-13.1, FR-13.3).
CREATE TABLE latest_price (
  instrument_id  uuid PRIMARY KEY REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  price          numeric(20,6) NOT NULL,
  prev_close     numeric(20,6),
  as_of          timestamptz NOT NULL,
  source         text NOT NULL
);
