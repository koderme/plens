SET search_path TO plens;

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
