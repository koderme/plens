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
