CREATE SCHEMA IF NOT EXISTS plens;
CREATE EXTENSION IF NOT EXISTS citext WITH SCHEMA plens;
SET search_path TO plens;

-- =============================================================================
-- Portfolio Lens · Release 1 schema · Flyway V1
-- PostgreSQL 16
--
-- Conventions
--   * Primary keys are UUID (gen_random_uuid), except append-only logs (bigint identity).
--   * Enumerations are TEXT + CHECK constraints, not PG enums, so later
--     migrations can add values without ALTER TYPE.
--   * Money: numeric(18,2) in INR. Prices/NAVs: numeric(20,6).
--     Quantities: numeric(24,8) (covers crypto and MF units).
--   * Timestamps are timestamptz (stored UTC, shown in IST). Business dates
--     (trade date, price date) are DATE in IST.
--   * Financial year is text 'YYYY-YY', e.g. '2026-27' (April–March).
--   * PAN and Aadhaar are never stored (COMP-7).
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS citext;

-- -----------------------------------------------------------------------------
-- Shared helpers
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

-- Blocks UPDATE and DELETE on audit tables (NFR-13, COMP-4).
-- The 5-year retention purge is the only exception: it must run as a member of
-- role pl_audit_purge AND set portfolio_lens.allow_audit_purge = 'on' in its
-- session. Any user can set the session setting, so the role check is what
-- actually guards it.
CREATE OR REPLACE FUNCTION forbid_audit_change() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE'
     AND current_setting('portfolio_lens.allow_audit_purge', true) = 'on'
     AND EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pl_audit_purge')
     AND pg_has_role(current_user, 'pl_audit_purge', 'MEMBER') THEN
    RETURN OLD;
  END IF;
  RAISE EXCEPTION '% on % is not allowed: audit records cannot be edited', TG_OP, TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;

-- -----------------------------------------------------------------------------
-- 1. Users, sign-in, consent                                  (FR-1.x, COMP-5)
-- -----------------------------------------------------------------------------

CREATE TABLE app_user (
  app_user_id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email                 citext      NOT NULL,
  password_hash         text,                         -- null until an advisor-created account is claimed
  role                  text        NOT NULL CHECK (role IN ('INVESTOR','ADVISOR','ADMIN')),
  status                text        NOT NULL DEFAULT 'PENDING_VERIFICATION'
                         CHECK (status IN ('PENDING_VERIFICATION','ACTIVE','AWAITING_CLAIM','DISABLED','DELETION_PENDING','DELETED')),
  full_name             text        NOT NULL,
  mobile                text,                         -- E.164, optional; used for SMS/WhatsApp opt-in
  email_verified_at     timestamptz,
  failed_signin_count   int         NOT NULL DEFAULT 0,
  locked_until          timestamptz,                  -- FR-1.6: 5 failures → 15 min lock
  last_signin_at        timestamptz,
  created_by_user_id    uuid REFERENCES app_user(app_user_id), -- advisor who set up the account (FR-10.2)
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  deleted_at            timestamptz
);
CREATE UNIQUE INDEX ux_app_user_email_live ON app_user (email) WHERE status <> 'DELETED';
CREATE TRIGGER trg_app_user_updated BEFORE UPDATE ON app_user FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Refresh tokens rotate on every use; reuse of a revoked token revokes the whole family (FR-1.4).
CREATE TABLE refresh_token (
  refresh_token_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  family_id        uuid        NOT NULL,
  token_hash       text        NOT NULL UNIQUE,       -- SHA-256 of the opaque token
  keep_signed_in   boolean     NOT NULL DEFAULT false,
  device_label     text,
  ip_address       inet,
  user_agent       text,
  issued_at        timestamptz NOT NULL DEFAULT now(),
  expires_at       timestamptz NOT NULL,
  revoked_at       timestamptz,
  revoked_reason   text CHECK (revoked_reason IN ('ROTATED','SIGN_OUT','SIGN_OUT_ALL','REUSE_DETECTED','PASSWORD_CHANGED','ADMIN')),
  replaced_by_id   uuid REFERENCES refresh_token(refresh_token_id)
);
CREATE INDEX ix_refresh_token_user ON refresh_token (user_id) WHERE revoked_at IS NULL;
CREATE INDEX ix_refresh_token_family ON refresh_token (family_id);

-- Single-use tokens sent by email: verification, password reset, account claim.
CREATE TABLE one_time_token (
  one_time_token_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  purpose     text        NOT NULL CHECK (purpose IN ('EMAIL_VERIFY','PASSWORD_RESET','ACCOUNT_CLAIM')),
  token_hash  text        NOT NULL UNIQUE,
  expires_at  timestamptz NOT NULL,                  -- reset: 30 min (FR-1.5); claim: 7 days
  used_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_one_time_token_user ON one_time_token (user_id, purpose);

CREATE TABLE consent_record (
  consent_record_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid        NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  purpose         text        NOT NULL CHECK (purpose IN ('DATA_PROCESSING','TERMS','MARKETING','SMS','WHATSAPP')),
  policy_version  text        NOT NULL,
  granted_at      timestamptz NOT NULL DEFAULT now(),
  withdrawn_at    timestamptz,
  ip_address      inet
);
CREATE INDEX ix_consent_user ON consent_record (user_id, purpose);

CREATE TABLE investor_profile (
  user_id                     uuid PRIMARY KEY REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  concentration_threshold_pct numeric(5,2),          -- overrides app_setting default (FR-5.5)
  default_benchmark_code      text,
  created_at                  timestamptz NOT NULL DEFAULT now(),
  updated_at                  timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER trg_investor_profile_updated BEFORE UPDATE ON investor_profile FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE advisor_profile (
  user_id              uuid PRIMARY KEY REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  firm_name            text        NOT NULL,
  ria_number           text        NOT NULL,          -- SEBI format INA000000000
  verification_status  text        NOT NULL DEFAULT 'PENDING' CHECK (verification_status IN ('PENDING','VERIFIED','REJECTED','SUSPENDED')),
  verified_by          uuid REFERENCES app_user(app_user_id),
  verified_at          timestamptz,
  rejection_reason     text,
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ck_ria_format CHECK (ria_number ~ '^INA[0-9]{9}$')
);
CREATE UNIQUE INDEX ux_advisor_ria ON advisor_profile (ria_number) WHERE verification_status <> 'REJECTED';
CREATE INDEX ix_advisor_pending ON advisor_profile (created_at) WHERE verification_status = 'PENDING';
CREATE TRIGGER trg_advisor_profile_updated BEFORE UPDATE ON advisor_profile FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 2. Advisor–client access                                    (FR-10.x, COMP-3)
-- -----------------------------------------------------------------------------

-- One row per advisor–client relationship attempt. History is kept: a removed
-- link stays REMOVED and a new invitation creates a new row.
CREATE TABLE advisor_client_link (
  advisor_client_link_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advisor_id        uuid        NOT NULL REFERENCES app_user(app_user_id),
  investor_id       uuid        REFERENCES app_user(app_user_id),      -- null while an email invite has no account yet
  initiated_by      text        NOT NULL CHECK (initiated_by IN ('ADVISOR_INVITE','ADVISOR_SETUP','INVESTOR_INVITE')),
  status            text        NOT NULL CHECK (status IN (
                       'INVITED',           -- advisor invited by email, client not yet responded
                       'AWAITING_CLAIM',    -- advisor set up the account, client has not claimed it
                       'PENDING_APPROVAL',  -- client has an account, request waiting for Approve/Decline
                       'ADVISOR_INVITED',   -- investor invited an advisor, advisor not yet accepted
                       'ACTIVE','DECLINED','REMOVED','EXPIRED','CANCELLED')),
  requested_level   text        CHECK (requested_level IN ('VIEW','MANAGE')),
  access_level      text        CHECK (access_level IN ('VIEW','MANAGE')),  -- set only by the investor (FR-10.3)
  invite_name       text,
  invite_email      citext,
  invite_mobile     text,
  invite_message    text,
  invite_token_hash text UNIQUE,
  invite_expires_at timestamptz,                               -- 7 days (FR-10.1)
  invite_sent_count int         NOT NULL DEFAULT 1,
  last_sent_at      timestamptz,
  approved_at       timestamptz,
  ended_at          timestamptz,
  ended_by          uuid REFERENCES app_user(app_user_id),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ck_active_has_level CHECK (status <> 'ACTIVE' OR (access_level IS NOT NULL AND investor_id IS NOT NULL AND approved_at IS NOT NULL))
);
-- At most one open or active link per advisor–investor pair.
CREATE UNIQUE INDEX ux_link_open_pair ON advisor_client_link (advisor_id, investor_id)
  WHERE investor_id IS NOT NULL AND status IN ('INVITED','AWAITING_CLAIM','PENDING_APPROVAL','ADVISOR_INVITED','ACTIVE');
CREATE INDEX ix_link_advisor ON advisor_client_link (advisor_id, status);
CREATE INDEX ix_link_investor ON advisor_client_link (investor_id, status);
CREATE INDEX ix_link_invite_email ON advisor_client_link (invite_email) WHERE investor_id IS NULL;
CREATE TRIGGER trg_link_updated BEFORE UPDATE ON advisor_client_link FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 3. Instruments, themes, indexes, prices                     (FR-13.x)
-- -----------------------------------------------------------------------------

CREATE TABLE theme (
  theme_id  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code        text NOT NULL UNIQUE,                  -- AI_DATA_CENTRES, EV, RENEWABLES, DEFENCE, HEALTHCARE
  name        text NOT NULL,
  description text,
  active      boolean NOT NULL DEFAULT true,
  sort_order  int NOT NULL DEFAULT 0,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER trg_theme_updated BEFORE UPDATE ON theme FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE instrument (
  instrument_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  asset_class        text NOT NULL CHECK (asset_class IN ('STOCK','ETF','MUTUAL_FUND','BOND','FD','GOLD','CRYPTO')),
  sub_type           text,                            -- e.g. SGB, GOLD_ETF, PHYSICAL_GOLD, EQUITY_FUND, DEBT_FUND
  isin               text,
  nse_symbol         text,
  bse_code           text,
  amfi_scheme_code   text,
  crypto_symbol      text,
  name               text NOT NULL,
  plan_type          text CHECK (plan_type IN ('REGULAR','DIRECT')),   -- mutual funds only
  fund_category      text,                            -- AMFI category, e.g. 'Large Cap Fund'
  sector             text,
  market_cap_bucket  text CHECK (market_cap_bucket IN ('LARGE','MID','SMALL')),
  expense_ratio_pct  numeric(6,4),
  tax_category       text NOT NULL DEFAULT 'EQUITY'
                     CHECK (tax_category IN ('EQUITY','EQUITY_FUND','DEBT_FUND','OTHER_FUND','SLAB','GOLD','CRYPTO','SGB')),
  is_custom          boolean NOT NULL DEFAULT false, -- user-created (FD, physical gold); visible only to owner
  owner_user_id      uuid REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  is_active          boolean NOT NULL DEFAULT true,
  history_loaded_at  timestamptz,                    -- 5-year backfill done (FR-13.5)
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ck_custom_owner CHECK (is_custom = (owner_user_id IS NOT NULL))
);
CREATE UNIQUE INDEX ux_instrument_isin ON instrument (isin) WHERE isin IS NOT NULL AND NOT is_custom;
CREATE UNIQUE INDEX ux_instrument_nse ON instrument (nse_symbol) WHERE nse_symbol IS NOT NULL;
CREATE UNIQUE INDEX ux_instrument_amfi ON instrument (amfi_scheme_code) WHERE amfi_scheme_code IS NOT NULL;
CREATE INDEX ix_instrument_name_fts ON instrument USING gin (to_tsvector('simple', name));
CREATE INDEX ix_instrument_owner ON instrument (owner_user_id) WHERE is_custom;
CREATE TRIGGER trg_instrument_updated BEFORE UPDATE ON instrument FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Alternative names seen in statements, used by the matcher (FR-2.5).
CREATE TABLE instrument_alias (
  instrument_alias_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  alias_norm     text NOT NULL,                       -- upper-cased, punctuation stripped
  source         text NOT NULL CHECK (source IN ('AMFI','BROKER','USER_FIX','ADMIN')),
  UNIQUE (alias_norm, instrument_id)
);
CREATE INDEX ix_alias_norm ON instrument_alias (alias_norm);

CREATE TABLE instrument_theme (
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  theme_id       uuid NOT NULL REFERENCES theme(theme_id) ON DELETE CASCADE,
  exposure_pct   numeric(5,2) NOT NULL DEFAULT 100 CHECK (exposure_pct > 0 AND exposure_pct <= 100),
  PRIMARY KEY (instrument_id, theme_id)
);

-- Monthly MF portfolio disclosures, for fund overlap (FR-5.6) and look-through sector/theme.
CREATE TABLE fund_holding (
  fund_id        uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  as_of          date NOT NULL,
  stock_id       uuid NOT NULL REFERENCES instrument(instrument_id),
  weight_pct     numeric(7,4) NOT NULL,
  PRIMARY KEY (fund_id, as_of, stock_id)
);

CREATE TABLE market_index (
  market_index_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code          text NOT NULL UNIQUE,                 -- NIFTY50, NIFTY500, SENSEX, plus category/sector indexes
  name          text NOT NULL,
  kind          text NOT NULL CHECK (kind IN ('BROAD','SECTOR','CATEGORY')),
  is_benchmark  boolean NOT NULL DEFAULT false,       -- shown in the Analytics selector (FR-5.1)
  provider_ref  text,
  active        boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE index_value (
  index_id    uuid NOT NULL REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  value_date  date NOT NULL,
  close       numeric(20,6) NOT NULL,
  PRIMARY KEY (index_id, value_date)
);

CREATE TABLE index_constituent (
  index_id       uuid NOT NULL REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  as_of          date NOT NULL,
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id),
  weight_pct     numeric(7,4) NOT NULL,
  PRIMARY KEY (index_id, as_of, instrument_id)
);

-- Daily closes, 5 years backfilled on first sight (FR-13.5).
CREATE TABLE price_history (
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  price_date     date NOT NULL,
  close          numeric(20,6) NOT NULL,
  adj_close      numeric(20,6),                       -- split/bonus adjusted
  source         text NOT NULL,
  PRIMARY KEY (instrument_id, price_date)
);

-- Latest intraday price, overwritten every 15 minutes (FR-13.1, FR-13.3).
CREATE TABLE latest_price (
  instrument_id  uuid PRIMARY KEY REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  price          numeric(20,6) NOT NULL,
  prev_close     numeric(20,6),
  as_of          timestamptz NOT NULL,
  source         text NOT NULL
);

CREATE TABLE latest_index_value (
  index_id    uuid PRIMARY KEY REFERENCES market_index(market_index_id) ON DELETE CASCADE,
  value       numeric(20,6) NOT NULL,
  prev_close  numeric(20,6),
  as_of       timestamptz NOT NULL
);

CREATE TABLE corporate_action (
  corporate_action_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  action_type    text NOT NULL CHECK (action_type IN ('SPLIT','BONUS','DIVIDEND','MERGER','DEMERGER')),
  ex_date        date NOT NULL,
  ratio_from     numeric(12,4),                       -- split 1:5 → from 1, to 5
  ratio_to       numeric(12,4),
  amount_per_unit numeric(20,6),                      -- dividend
  applied_at     timestamptz,                         -- when holdings were adjusted (FR-13.6)
  source         text NOT NULL,
  UNIQUE (instrument_id, action_type, ex_date)
);

CREATE TABLE market_holiday (
  holiday_date  date PRIMARY KEY,
  exchange      text NOT NULL DEFAULT 'NSE',
  description   text
);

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

-- -----------------------------------------------------------------------------
-- 4. Portfolios, holdings, transactions, lots                 (FR-3.x)
-- -----------------------------------------------------------------------------

-- Release 1 has exactly one portfolio per investor; the table exists so that
-- the API is portfolio-scoped and multiple portfolios can come later.
CREATE TABLE portfolio (
  portfolio_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id    uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  name        text NOT NULL DEFAULT 'My portfolio',
  is_default  boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ux_portfolio_default ON portfolio (owner_id) WHERE is_default;
CREATE TRIGGER trg_portfolio_updated BEFORE UPDATE ON portfolio FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE holding (
  holding_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id     uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  instrument_id    uuid NOT NULL REFERENCES instrument(instrument_id),
  folio_or_account text,                              -- MF folio or demat account (masked); '' when unknown
  quantity         numeric(24,8) NOT NULL CHECK (quantity >= 0),
  avg_cost         numeric(20,6) NOT NULL CHECK (avg_cost >= 0),
  invested_amount  numeric(18,2) NOT NULL,
  first_acquired   date,
  cost_basis       text NOT NULL DEFAULT 'STATEMENT' CHECK (cost_basis IN ('LOTS','STATEMENT','MANUAL')),
  source           text NOT NULL CHECK (source IN ('IMPORT','MANUAL')),
  last_upload_id   uuid,                              -- FK added after upload table
  last_statement_date date,
  closed_at        timestamptz,                       -- quantity reached 0
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (portfolio_id, instrument_id, folio_or_account)
);
CREATE INDEX ix_holding_portfolio ON holding (portfolio_id) WHERE closed_at IS NULL;
CREATE TRIGGER trg_holding_updated BEFORE UPDATE ON holding FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Fixed-deposit and bond terms (FR-3.8). Value is computed from these, not from a price feed.
CREATE TABLE fixed_income_detail (
  holding_id         uuid PRIMARY KEY REFERENCES holding(holding_id) ON DELETE CASCADE,
  issuer             text NOT NULL,
  principal          numeric(18,2) NOT NULL,
  rate_pct           numeric(6,3) NOT NULL,
  compounding        text NOT NULL CHECK (compounding IN ('SIMPLE','MONTHLY','QUARTERLY','HALF_YEARLY','YEARLY','CUMULATIVE')),
  payout             text NOT NULL CHECK (payout IN ('CUMULATIVE','MONTHLY','QUARTERLY','YEARLY')),
  start_date         date NOT NULL,
  maturity_date      date NOT NULL,
  CHECK (maturity_date > start_date)
);
CREATE INDEX ix_fi_maturity ON fixed_income_detail (maturity_date);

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

-- Buy lots, consumed FIFO by sells. Rebuilt from txn whenever a holding's transactions change.
CREATE TABLE tax_lot (
  tax_lot_id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  holding_id         uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  buy_txn_id         uuid REFERENCES txn(txn_id) ON DELETE CASCADE,
  acquired_date      date NOT NULL,
  quantity_original  numeric(24,8) NOT NULL,
  quantity_open      numeric(24,8) NOT NULL CHECK (quantity_open >= 0),
  cost_per_unit      numeric(20,6) NOT NULL,
  fmv_31jan2018      numeric(20,6),                   -- grandfathering for equity bought before 1 Feb 2018
  long_term_on       date NOT NULL                    -- date the lot turns long-term under the active rule set
);
CREATE INDEX ix_lot_holding_open ON tax_lot (holding_id) WHERE quantity_open > 0;
CREATE INDEX ix_lot_long_term_on ON tax_lot (long_term_on) WHERE quantity_open > 0;

CREATE TABLE realised_gain (
  realised_gain_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id    uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  holding_id      uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  sell_txn_id     uuid NOT NULL REFERENCES txn(txn_id) ON DELETE CASCADE,
  lot_id          uuid REFERENCES tax_lot(tax_lot_id) ON DELETE SET NULL,
  quantity        numeric(24,8) NOT NULL,
  proceeds        numeric(18,2) NOT NULL,
  cost            numeric(18,2) NOT NULL,
  gain            numeric(18,2) NOT NULL,
  term            text NOT NULL CHECK (term IN ('SHORT','LONG','SLAB','FLAT')),
  financial_year  text NOT NULL CHECK (financial_year ~ '^[0-9]{4}-[0-9]{2}$')
);
CREATE INDEX ix_realised_fy ON realised_gain (portfolio_id, financial_year);

-- Daily portfolio value snapshot, computed after EOD close; drives the value chart and XIRR history.
CREATE TABLE portfolio_value_daily (
  portfolio_id     uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  value_date       date NOT NULL,
  market_value     numeric(18,2) NOT NULL,
  invested_amount  numeric(18,2) NOT NULL,
  net_flow         numeric(18,2) NOT NULL DEFAULT 0,  -- buys − sells that day, for time-weighted return
  PRIMARY KEY (portfolio_id, value_date)
);

-- -----------------------------------------------------------------------------
-- 5. Uploads and parsing                                      (FR-2.x)
-- -----------------------------------------------------------------------------

CREATE TABLE column_mapping_template (
  column_mapping_template_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id     uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  name              text NOT NULL,
  header_signature  text NOT NULL,                    -- normalised header row hash, to auto-pick the template
  mapping           jsonb NOT NULL,                   -- {"isin":"ISIN Code","quantity":"Qty",...}
  created_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (owner_user_id, header_signature)
);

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

-- -----------------------------------------------------------------------------
-- 6. Projections and goals                                    (FR-6.x)
-- -----------------------------------------------------------------------------

CREATE TABLE projection_setting (
  portfolio_id   uuid PRIMARY KEY REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  monthly_sip    numeric(18,2) NOT NULL DEFAULT 0 CHECK (monthly_sip >= 0),
  years_ahead    int NOT NULL DEFAULT 10 CHECK (years_ahead BETWEEN 1 AND 30),
  real_terms     boolean NOT NULL DEFAULT false,
  inflation_pct  numeric(5,2) NOT NULL DEFAULT 6.00,
  updated_at     timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE goal (
  goal_id      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id   uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  name           text NOT NULL,
  target_amount  numeric(18,2) NOT NULL CHECK (target_amount > 0),
  target_year    int NOT NULL CHECK (target_year BETWEEN 2026 AND 2100),
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_goal_portfolio ON goal (portfolio_id);
CREATE TRIGGER trg_goal_updated BEFORE UPDATE ON goal FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 7. Deep Lens                                                (FR-7.x)
-- -----------------------------------------------------------------------------

-- Tax rates, holding periods, exemptions per financial year (FR-7.9). Only one ACTIVE per year.
CREATE TABLE tax_rule_set (
  tax_rule_set_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  financial_year  text NOT NULL CHECK (financial_year ~ '^[0-9]{4}-[0-9]{2}$'),
  version         int  NOT NULL,
  status          text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
  rules           jsonb NOT NULL,                     -- see design/README.md §Tax rule set
  notes           text,
  created_by      uuid NOT NULL REFERENCES app_user(app_user_id),
  activated_by    uuid REFERENCES app_user(app_user_id),
  activated_at    timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (financial_year, version)
);
CREATE UNIQUE INDEX ux_tax_rule_active ON tax_rule_set (financial_year) WHERE status = 'ACTIVE';

CREATE TABLE deep_lens_run (
  deep_lens_run_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id      uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  mode              text NOT NULL DEFAULT 'BASIC' CHECK (mode IN ('BASIC','ADVANCED')),
  trigger_type      text NOT NULL CHECK (trigger_type IN ('IMPORT','NIGHTLY','USER','ADVISOR')),
  triggered_by      uuid REFERENCES app_user(app_user_id),
  tax_rule_set_id   uuid NOT NULL REFERENCES tax_rule_set(tax_rule_set_id),
  status            text NOT NULL DEFAULT 'QUEUED' CHECK (status IN ('QUEUED','RUNNING','SUCCEEDED','FAILED')),
  holdings_checked  int,
  summary           jsonb,      -- {possibleTaxSaving, taxActions, gainActions, themesBelowMarket}
  assumptions       jsonb,      -- tax rules stated to the user (FR-7.8)
  ai_provider       text,
  ai_fallback_used  boolean NOT NULL DEFAULT false,
  error_message     text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  started_at        timestamptz,
  finished_at       timestamptz
);
CREATE INDEX ix_dl_run_portfolio_recent ON deep_lens_run (portfolio_id, created_at DESC);

CREATE TABLE insight (
  insight_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  run_id          uuid NOT NULL REFERENCES deep_lens_run(deep_lens_run_id) ON DELETE CASCADE,
  portfolio_id    uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  category        text NOT NULL CHECK (category IN ('TAX','GAIN','THEME')),
  insight_type    text NOT NULL CHECK (insight_type IN (
                    'TAX_LOSS_HARVEST','TURNS_LONG_TERM_SOON','LTCG_EXEMPTION_UNUSED',
                    'UNDERPERFORMER','FUND_OVERLAP','FEE_COST','THEME_UNDERWEIGHT','THEME_OVERWEIGHT','CONCENTRATION')),
  fingerprint     text NOT NULL,                      -- stable key across runs, so "new" can be detected (FR-4.6)
  title           text NOT NULL,
  detail          text NOT NULL,
  why_text        text NOT NULL,
  why_source      text NOT NULL CHECK (why_source IN ('MODEL','TEMPLATE')),
  metrics         jsonb NOT NULL,                     -- every figure, computed by the rules engine (FR-7.7)
  impact_amount   numeric(18,2),                      -- ₹ saving or cost, for ranking
  rank            int NOT NULL,
  is_new          boolean NOT NULL DEFAULT true,      -- fingerprint not in previous run
  first_seen_at   timestamptz NOT NULL DEFAULT now(),
  opened_at       timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_insight_run ON insight (run_id, rank);
CREATE INDEX ix_insight_portfolio_type ON insight (portfolio_id, insight_type);

CREATE TABLE insight_holding (
  insight_id  uuid NOT NULL REFERENCES insight(insight_id) ON DELETE CASCADE,
  holding_id  uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  PRIMARY KEY (insight_id, holding_id)
);

-- -----------------------------------------------------------------------------
-- 8. Advisor workspace: suggestions, notes, alerts            (FR-9.x, FR-11.x)
-- -----------------------------------------------------------------------------

CREATE TABLE suggestion (
  suggestion_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  link_id            uuid NOT NULL REFERENCES advisor_client_link(advisor_client_link_id),
  advisor_id         uuid NOT NULL REFERENCES app_user(app_user_id),
  investor_id        uuid NOT NULL REFERENCES app_user(app_user_id),
  portfolio_id       uuid NOT NULL REFERENCES portfolio(portfolio_id),
  insight_id         uuid REFERENCES insight(insight_id) ON DELETE SET NULL,
  advisor_ria_number text NOT NULL,                   -- snapshot at send time (FR-11.6)
  advisor_firm_name  text NOT NULL,
  title              text NOT NULL,
  reasoning          text NOT NULL,
  holding_refs       jsonb NOT NULL DEFAULT '[]',     -- [{holdingId, instrumentName}] snapshot
  status             text NOT NULL DEFAULT 'WAITING' CHECK (status IN ('WAITING','ACCEPTED','REJECTED','EXPIRED')),
  reply              text,
  sent_at            timestamptz NOT NULL DEFAULT now(),
  expires_at         timestamptz NOT NULL,            -- sent_at + 30 days default (FR-11.5)
  answered_at        timestamptz
);
CREATE INDEX ix_suggestion_investor ON suggestion (investor_id, status);
CREATE INDEX ix_suggestion_link ON suggestion (link_id, sent_at DESC);
CREATE INDEX ix_suggestion_expiry ON suggestion (expires_at) WHERE status = 'WAITING';

-- Suggestions are audit records: content can never change, and the status may
-- move only once, from WAITING to an answer or EXPIRED (FR-11.6, NFR-13).
CREATE OR REPLACE FUNCTION guard_suggestion_update() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.status <> 'WAITING' THEN
    RAISE EXCEPTION 'suggestion % is already %', OLD.suggestion_id, OLD.status USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF (NEW.link_id, NEW.advisor_id, NEW.investor_id, NEW.portfolio_id, NEW.advisor_ria_number,
      NEW.advisor_firm_name, NEW.title, NEW.reasoning, NEW.holding_refs, NEW.sent_at, NEW.expires_at)
     IS DISTINCT FROM
     (OLD.link_id, OLD.advisor_id, OLD.investor_id, OLD.portfolio_id, OLD.advisor_ria_number,
      OLD.advisor_firm_name, OLD.title, OLD.reasoning, OLD.holding_refs, OLD.sent_at, OLD.expires_at) THEN
    RAISE EXCEPTION 'suggestion content cannot be edited' USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_suggestion_guard BEFORE UPDATE ON suggestion FOR EACH ROW EXECUTE FUNCTION guard_suggestion_update();
CREATE TRIGGER trg_suggestion_no_delete BEFORE DELETE ON suggestion FOR EACH ROW EXECUTE FUNCTION forbid_audit_change();

CREATE TABLE advisor_note (
  advisor_note_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advisor_id   uuid NOT NULL REFERENCES app_user(app_user_id),
  investor_id  uuid NOT NULL REFERENCES app_user(app_user_id),
  link_id      uuid NOT NULL REFERENCES advisor_client_link(advisor_client_link_id),
  body         text NOT NULL,
  visibility   text NOT NULL CHECK (visibility IN ('PRIVATE','SHARED')),
  note_date    date NOT NULL DEFAULT CURRENT_DATE,
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_note_advisor_investor ON advisor_note (advisor_id, investor_id, note_date DESC);
CREATE INDEX ix_note_shared ON advisor_note (investor_id) WHERE visibility = 'SHARED';
CREATE TRIGGER trg_note_updated BEFORE UPDATE ON advisor_note FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Alerts shown on Advisor home (FR-9.3). Generated by the worker after Deep Lens,
-- the nightly stale-data check and the maturity check; resolved when the condition clears.
CREATE TABLE portfolio_alert (
  portfolio_alert_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  portfolio_id  uuid NOT NULL REFERENCES portfolio(portfolio_id) ON DELETE CASCADE,
  alert_type    text NOT NULL CHECK (alert_type IN ('TAX','RISK','MATURITY','STALE_DATA')),
  severity      text NOT NULL CHECK (severity IN ('INFO','WARNING','URGENT')),
  title         text NOT NULL,
  fingerprint   text NOT NULL,
  insight_id    uuid REFERENCES insight(insight_id) ON DELETE SET NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  resolved_at   timestamptz
);
CREATE UNIQUE INDEX ux_alert_open ON portfolio_alert (portfolio_id, fingerprint) WHERE resolved_at IS NULL;

-- -----------------------------------------------------------------------------
-- 9. Activity log (append-only)                               (FR-9.7, FR-10.6, NFR-13)
-- -----------------------------------------------------------------------------

CREATE TABLE activity_log (
  activity_log_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  occurred_at      timestamptz NOT NULL DEFAULT now(),
  actor_user_id    uuid,                              -- no FK: the log outlives deleted accounts
  actor_role       text NOT NULL CHECK (actor_role IN ('INVESTOR','ADVISOR','ADMIN','SYSTEM')),
  actor_ria_number text,
  subject_investor_id uuid,                           -- whose portfolio was acted on
  link_id          uuid,
  action           text NOT NULL,                     -- e.g. UPLOAD_STATEMENT, EDIT_HOLDING, RUN_DEEP_LENS, SEND_SUGGESTION, ACCESS_CHANGED
  entity_type      text,
  entity_id        uuid,
  summary          text NOT NULL,                     -- human-readable line shown in the activity lists
  details          jsonb,
  ip_address       inet,
  request_id       text
);
CREATE INDEX ix_activity_subject ON activity_log (subject_investor_id, occurred_at DESC);
CREATE INDEX ix_activity_link ON activity_log (link_id, occurred_at DESC);
CREATE INDEX ix_activity_actor ON activity_log (actor_user_id, occurred_at DESC);
CREATE TRIGGER trg_activity_no_update BEFORE UPDATE OR DELETE ON activity_log FOR EACH ROW EXECUTE FUNCTION forbid_audit_change();

-- -----------------------------------------------------------------------------
-- 10. Notifications                                           (FR-12.x)
-- -----------------------------------------------------------------------------

CREATE TABLE notification (
  notification_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  type        text NOT NULL CHECK (type IN (
                'IMPORT_FINISHED','IMPORT_FAILED','NEW_SUGGESTION','SUGGESTION_ANSWERED','ACCESS_REQUEST',
                'ACCESS_CHANGED','INVITE_ACCEPTED','DEEP_LENS_INSIGHTS','ADVISOR_VERIFIED','WEEKLY_DIGEST','SECURITY')),
  title       text NOT NULL,
  body        text,
  link_path   text,                                   -- in-app route, e.g. /deep-lens#insight-…
  read_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_notification_unread ON notification (user_id, created_at DESC) WHERE read_at IS NULL;
CREATE INDEX ix_notification_user ON notification (user_id, created_at DESC);

CREATE TABLE notification_preference (
  user_id    uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  type       text NOT NULL,
  channel    text NOT NULL CHECK (channel IN ('IN_APP','EMAIL','SMS','WHATSAPP')),
  enabled    boolean NOT NULL,
  PRIMARY KEY (user_id, type, channel)
);

-- Outbound email/SMS/WhatsApp, sent by the worker.
CREATE TABLE message_delivery (
  message_delivery_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             uuid REFERENCES app_user(app_user_id) ON DELETE SET NULL,
  to_address          text NOT NULL,                  -- email or E.164
  channel             text NOT NULL CHECK (channel IN ('EMAIL','SMS','WHATSAPP')),
  template_code       text NOT NULL,
  template_params     jsonb NOT NULL DEFAULT '{}',
  status              text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','SENT','FAILED','BOUNCED','SUPPRESSED')),
  attempts            int NOT NULL DEFAULT 0,
  provider_message_id text,
  last_error          text,
  created_at          timestamptz NOT NULL DEFAULT now(),
  sent_at             timestamptz
);
CREATE INDEX ix_delivery_pending ON message_delivery (created_at) WHERE status = 'PENDING';

-- -----------------------------------------------------------------------------
-- 11. Background jobs (Postgres-backed queue, see design/README.md D-12)
-- -----------------------------------------------------------------------------

CREATE TABLE job (
  job_id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_type       text NOT NULL,                       -- PARSE_UPLOAD, IMPORT_UPLOAD, RUN_DEEP_LENS, SEND_MESSAGE, BACKFILL_HISTORY, ...
  payload        jsonb NOT NULL,
  dedupe_key     text,                                -- prevents two queued jobs for the same thing
  status         text NOT NULL DEFAULT 'QUEUED' CHECK (status IN ('QUEUED','RUNNING','SUCCEEDED','FAILED','DEAD')),
  priority       int NOT NULL DEFAULT 5,              -- lower runs first; user-facing parse = 1
  run_at         timestamptz NOT NULL DEFAULT now(),
  attempts       int NOT NULL DEFAULT 0,
  max_attempts   int NOT NULL DEFAULT 5,
  locked_by      text,
  locked_until   timestamptz,
  last_error     text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  finished_at    timestamptz
);
-- Workers claim with: SELECT … WHERE status='QUEUED' AND run_at<=now() ORDER BY priority, run_at FOR UPDATE SKIP LOCKED LIMIT n
CREATE INDEX ix_job_ready ON job (priority, run_at) WHERE status = 'QUEUED';
CREATE INDEX ix_job_stuck ON job (locked_until) WHERE status = 'RUNNING';
CREATE UNIQUE INDEX ux_job_dedupe ON job (job_type, dedupe_key) WHERE dedupe_key IS NOT NULL AND status IN ('QUEUED','RUNNING');

-- Prevents two worker pods from running the same scheduled job (ShedLock layout).
CREATE TABLE shedlock (
  name        varchar(64) PRIMARY KEY,
  lock_until  timestamp NOT NULL,
  locked_at   timestamp NOT NULL,
  locked_by   varchar(255) NOT NULL
);

-- -----------------------------------------------------------------------------
-- 12. Settings and account requests                           (FR-14.x)
-- -----------------------------------------------------------------------------

CREATE TABLE app_setting (
  key         text PRIMARY KEY,
  value       jsonb NOT NULL,
  description text,
  updated_by  uuid REFERENCES app_user(app_user_id),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE account_request (
  account_request_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       uuid NOT NULL REFERENCES app_user(app_user_id),
  request_type  text NOT NULL CHECK (request_type IN ('EXPORT','DELETE')),
  status        text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','PROCESSING','COMPLETED','CANCELLED','FAILED')),
  export_key    text,                                 -- S3 key of the export zip; link expires in 7 days
  requested_at  timestamptz NOT NULL DEFAULT now(),
  due_by        timestamptz NOT NULL,                 -- delete: requested_at + 30 days (FR-14.2)
  completed_at  timestamptz
);
CREATE INDEX ix_account_request_open ON account_request (due_by) WHERE status IN ('PENDING','PROCESSING');

-- -----------------------------------------------------------------------------
-- Seed reference data
-- -----------------------------------------------------------------------------

INSERT INTO app_setting (key, value, description) VALUES
  ('concentration.top3.thresholdPct',   '30',     'FR-5.5 warning when top 3 holdings exceed this share of value'),
  ('projection.bearRatePct',            '8',      'FR-6.2 bear-case annual return'),
  ('projection.bullRatePct',            '16',     'FR-6.2 bull-case annual return'),
  ('projection.inflationPct',           '6',      'FR-6.1 default inflation'),
  ('projection.minHistoryYears',        '1',      'Below this, the base case uses the blended category rate instead of XIRR'),
  ('suggestion.expiryDays',             '30',     'FR-11.5'),
  ('invite.expiryDays',                 '7',      'FR-10.1'),
  ('advisor.staleStatementDays',        '30',     'FR-9.2'),
  ('deepLens.turnsLongTermWindowDays',  '60',     'FR-7.3'),
  ('deepLens.underperformYears',        '2',      'FR-7.4'),
  ('upload.fileRetentionHours',         '24',     'FR-2.11 after successful import'),
  ('upload.unimportedRetentionDays',    '7',      'Files never imported are deleted after this'),
  ('ai.timeoutMs',                      '10000',  'NFR-15');

INSERT INTO market_index (code, name, kind, is_benchmark) VALUES
  ('NIFTY50',  'Nifty 50',  'BROAD', true),
  ('NIFTY500', 'Nifty 500', 'BROAD', true),
  ('SENSEX',   'S&P BSE Sensex', 'BROAD', true);

INSERT INTO theme (code, name, sort_order) VALUES
  ('AI_DATA_CENTRES', 'AI and data centres', 1),
  ('EV',              'Electric vehicles',   2),
  ('RENEWABLES',      'Renewables',          3),
  ('DEFENCE',         'Defence',             4),
  ('HEALTHCARE',      'Healthcare',          5);
