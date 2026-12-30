SET search_path TO plens;

CREATE TABLE parsed_row (
  parsed_row_id   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  upload_id         uuid NOT NULL REFERENCES upload(upload_id) ON DELETE CASCADE,
  row_no            int  NOT NULL,
  raw               jsonb NOT NULL,                   -- parsed fields as read, PAN removed by the parser
  row_kind          text NOT NULL DEFAULT 'HOLDING' CHECK (row_kind IN ('HOLDING','TRANSACTION')),
  isin              text,
  symbol            text,
  name              text,
  folio_or_account  text,
  quantity          numeric(24,8),
  avg_cost          numeric(20,6),
  invested_amount   numeric(18,2),
  market_value      numeric(18,2),
  plan_type         text CHECK (plan_type IN ('REGULAR','DIRECT')),
  match_status      text NOT NULL CHECK (match_status IN ('MATCHED','NEEDS_REVIEW','SKIPPED')),
  match_method      text CHECK (match_method IN ('ISIN','SYMBOL','NAME','USER')),
  match_confidence  numeric(4,3),
  review_reason     text,                             -- e.g. 'No ISIN; 2 funds share this name'
  instrument_id     uuid REFERENCES instrument(instrument_id),
  UNIQUE (upload_id, row_no)
);

CREATE INDEX ix_parsed_row_review ON parsed_row (upload_id) WHERE match_status = 'NEEDS_REVIEW';
