SET search_path TO plens;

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
