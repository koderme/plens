SET search_path TO plens;

-- Daily closes, 5 years backfilled on first sight (FR-13.5).
CREATE TABLE price_history (
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  price_date     date NOT NULL,
  close          numeric(20,6) NOT NULL,
  adj_close      numeric(20,6),                       -- split/bonus adjusted
  source         text NOT NULL,
  PRIMARY KEY (instrument_id, price_date)
);
