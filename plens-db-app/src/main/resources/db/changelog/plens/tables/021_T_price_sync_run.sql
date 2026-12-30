SET search_path TO plens;

CREATE TABLE price_sync_run (
  price_sync_run_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_type           text NOT NULL CHECK (job_type IN ('EQUITY_INTRADAY','INDEX_INTRADAY','GOLD','CRYPTO','AMFI_NAV','EOD_CLOSE','HISTORY_BACKFILL','CORPORATE_ACTIONS','FUND_HOLDINGS')),
  provider           text NOT NULL,
  scheduled_for      timestamptz NOT NULL,
  started_at         timestamptz NOT NULL DEFAULT now(),
  finished_at        timestamptz,
  status             text NOT NULL DEFAULT 'RUNNING' CHECK (status IN ('RUNNING','SUCCEEDED','PARTIAL','FAILED')),
  instruments_total  int,
  instruments_ok     int,
  attempt            int NOT NULL DEFAULT 1,
  error_message      text
);

CREATE INDEX ix_price_sync_recent ON price_sync_run (job_type, started_at DESC);
