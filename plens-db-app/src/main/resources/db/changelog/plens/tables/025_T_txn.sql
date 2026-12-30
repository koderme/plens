SET search_path TO plens;

CREATE TABLE txn (
  txn_id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id   uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  holding_id     uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  txn_type       text NOT NULL CHECK (txn_type IN ('BUY','SELL','DIVIDEND','INTEREST','SPLIT','BONUS','SWITCH_IN','SWITCH_OUT','OPENING_BALANCE')),
  trade_date     date NOT NULL,
  quantity       numeric(24,8),
  price          numeric(20,6),
  amount         numeric(18,2) NOT NULL,
  charges        numeric(18,2) NOT NULL DEFAULT 0,
  source         text NOT NULL CHECK (source IN ('IMPORT','MANUAL','CORPORATE_ACTION')),
  upload_id      uuid,                                -- FK added after upload table
  dedupe_key     text,                                -- hash of (source fields) so re-imports add nothing (FR-2.7)
  note           text,
  created_by     uuid REFERENCES app_user(app_user_id),
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX ux_txn_dedupe ON txn (portfolio_id, dedupe_key) WHERE dedupe_key IS NOT NULL;

CREATE INDEX ix_txn_holding_date ON txn (holding_id, trade_date);

CREATE TRIGGER trg_txn_updated BEFORE UPDATE ON txn FOR EACH ROW EXECUTE FUNCTION set_updated_at();
