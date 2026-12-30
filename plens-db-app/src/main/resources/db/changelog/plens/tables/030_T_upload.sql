SET search_path TO plens;

CREATE TABLE upload (
  upload_id        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id       uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  uploaded_by        uuid NOT NULL REFERENCES app_user(app_user_id),
  source_type        text NOT NULL CHECK (source_type IN ('CAS_CAMS_KFINTECH','CAS_NSDL_CDSL','ZERODHA','GROWW','UPSTOX','CONTRACT_NOTE','GENERIC_TABULAR')),
  original_filename  text NOT NULL,
  content_type       text NOT NULL,
  size_bytes         bigint NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 20971520),  -- 20 MB (FR-2.3)
  sha256             text NOT NULL,                   -- of the original file
  storage_key        text,                            -- S3 key of the stored (decrypted, SSE-KMS) file; null after deletion
  status             text NOT NULL DEFAULT 'QUEUED' CHECK (status IN (
                        'QUEUED','PARSING','NEEDS_MAPPING','NEEDS_REVIEW','READY','IMPORTING','IMPORTED','FAILED')),
  progress_pct       int NOT NULL DEFAULT 0 CHECK (progress_pct BETWEEN 0 AND 100),
  failure_code       text CHECK (failure_code IN ('MALWARE','WRONG_PASSWORD','UNSUPPORTED_FORMAT','CORRUPT_FILE','NO_ROWS','TIMEOUT','INTERNAL')),
  failure_message    text,
  template_id        uuid REFERENCES column_mapping_template(column_mapping_template_id) ON DELETE SET NULL,
  statement_date     date,
  rows_total         int,
  rows_matched       int,
  rows_needs_review  int,
  rows_skipped       int,
  holdings_added     int,
  holdings_updated   int,
  created_at         timestamptz NOT NULL DEFAULT now(),
  parsed_at          timestamptz,
  imported_at        timestamptz,
  file_delete_after  timestamptz,                     -- imported_at + 24 h, or created_at + 7 days if never imported
  file_deleted_at    timestamptz
);

CREATE INDEX ix_upload_portfolio_recent ON upload (portfolio_id, created_at DESC);

CREATE INDEX ix_upload_file_cleanup ON upload (file_delete_after) WHERE file_deleted_at IS NULL AND storage_key IS NOT NULL;

CREATE INDEX ix_upload_failed ON upload (created_at DESC) WHERE status = 'FAILED';

ALTER TABLE holding ADD CONSTRAINT fk_holding_last_upload FOREIGN KEY (last_upload_id) REFERENCES upload(upload_id) ON DELETE SET NULL;

ALTER TABLE txn     ADD CONSTRAINT fk_txn_upload          FOREIGN KEY (upload_id)      REFERENCES upload(upload_id) ON DELETE SET NULL;
