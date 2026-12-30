/*
  1. type psql
  2. enter db, user, password...
  3. \c plens plens_user_rw
  4. \i D:/temp/insert_mock_data.sql
*/
SET search_path TO plens;

-- Development/demo fixture for all 48 schema tables.
-- UUID columns use the reserved f0000000-... namespace; UUIDs cannot contain
-- the literal text "mock". Text identifiers and descriptive values are tagged.
-- This file is standalone and is not included by the Liquibase changelog.

BEGIN;

-- Users and identity
INSERT INTO app_user (
  app_user_id, email, role, status, full_name, email_verified_at, created_by_user_id
) VALUES
  ('f0000000-0000-4000-8000-000000000001', 'mock.admin@example.test',    'ADMIN',    'ACTIVE', 'MOCK Demo Admin',    '2026-12-01 09:00:00+05:30', NULL),
  ('f0000000-0000-4000-8000-000000000002', 'mock.advisor@example.test',  'ADVISOR',  'ACTIVE', 'MOCK Demo Advisor',  '2026-12-01 09:00:00+05:30', 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000003', 'mock.investor1@example.test','INVESTOR', 'ACTIVE', 'MOCK Investor One',  '2026-12-01 09:00:00+05:30', 'f0000000-0000-4000-8000-000000000002'),
  ('f0000000-0000-4000-8000-000000000004', 'mock.investor2@example.test','INVESTOR', 'ACTIVE', 'MOCK Investor Two',  '2026-12-01 09:00:00+05:30', 'f0000000-0000-4000-8000-000000000002')
ON CONFLICT (app_user_id) DO NOTHING;

INSERT INTO refresh_token (
  refresh_token_id, user_id, family_id, token_hash, device_label, ip_address,
  user_agent, issued_at, expires_at
) VALUES (
  'f0000000-0000-4000-8000-000000000005',
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000105',
  'mock-refresh-token-hash-v1', 'MOCK Demo Browser', '192.0.2.10',
  'MOCK fixture', '2026-12-01 09:00:00+05:30', '2027-12-01 09:00:00+05:30'
) ON CONFLICT (refresh_token_id) DO NOTHING;

INSERT INTO one_time_token (
  one_time_token_id, user_id, purpose, token_hash, expires_at
) VALUES (
  'f0000000-0000-4000-8000-000000000006',
  'f0000000-0000-4000-8000-000000000003',
  'EMAIL_VERIFY', 'mock-one-time-token-hash-v1', '2027-01-01 09:00:00+05:30'
) ON CONFLICT (one_time_token_id) DO NOTHING;

INSERT INTO consent_record (
  consent_record_id, user_id, purpose, policy_version, granted_at, ip_address
) VALUES (
  'f0000000-0000-4000-8000-000000000007',
  'f0000000-0000-4000-8000-000000000003',
  'DATA_PROCESSING', 'mock-policy-v1', '2026-12-01 09:05:00+05:30', '192.0.2.11'
) ON CONFLICT (consent_record_id) DO NOTHING;

INSERT INTO investor_profile (user_id, concentration_threshold_pct, default_benchmark_code)
VALUES
  ('f0000000-0000-4000-8000-000000000003', 25.00, 'mock_nifty_demo'),
  ('f0000000-0000-4000-8000-000000000004', 30.00, 'mock_nifty_demo')
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO advisor_profile (
  user_id, firm_name, ria_number, verification_status, verified_by, verified_at
) VALUES (
  'f0000000-0000-4000-8000-000000000002',
  'MOCK Advisory Partners', 'INA000000001', 'VERIFIED',
  'f0000000-0000-4000-8000-000000000001', '2026-12-01 10:00:00+05:30'
) ON CONFLICT (user_id) DO NOTHING;

INSERT INTO advisor_client_link (
  advisor_client_link_id, advisor_id, investor_id, initiated_by, status,
  requested_level, access_level, invite_name, invite_email, invite_message,
  approved_at, created_at, updated_at
) VALUES
  (
    'f0000000-0000-4000-8000-000000000008',
    'f0000000-0000-4000-8000-000000000002',
    'f0000000-0000-4000-8000-000000000003',
    'ADVISOR_SETUP', 'ACTIVE', 'MANAGE', 'VIEW', 'MOCK Investor One',
    'mock.investor1@example.test', 'MOCK demo client relationship',
    '2026-12-02 10:00:00+05:30', '2026-12-01 10:00:00+05:30', '2026-12-02 10:00:00+05:30'
  ),
  (
    'f0000000-0000-4000-8000-000000000009',
    'f0000000-0000-4000-8000-000000000002',
    'f0000000-0000-4000-8000-000000000004',
    'ADVISOR_INVITE', 'PENDING_APPROVAL', 'VIEW', NULL, 'MOCK Investor Two',
    'mock.investor2@example.test', 'MOCK demo access request',
    NULL, '2026-12-03 10:00:00+05:30', '2026-12-03 10:00:00+05:30'
  )
ON CONFLICT (advisor_client_link_id) DO NOTHING;

-- Reference, market and instrument data
INSERT INTO theme (theme_id, code, name, description, sort_order)
VALUES (
  'f0000000-0000-4000-8000-000000000010',
  'mock_growth', 'MOCK Growth', 'MOCK fixture investment theme', 900
) ON CONFLICT (theme_id) DO NOTHING;

INSERT INTO instrument (
  instrument_id, asset_class, sub_type, isin, nse_symbol, amfi_scheme_code,
  name, plan_type, fund_category, sector, market_cap_bucket, expense_ratio_pct,
  tax_category, is_custom, owner_user_id, is_active, history_loaded_at
) VALUES
  (
    'f0000000-0000-4000-8000-000000000011',
    'STOCK', NULL, 'MOCK00000001', 'MOCKCO', NULL,
    'MOCK Industries Ltd', NULL, NULL, 'Industrials', 'MID', NULL,
    'EQUITY', false, NULL, true, '2026-12-01 00:00:00+05:30'
  ),
  (
    'f0000000-0000-4000-8000-000000000012',
    'MUTUAL_FUND', NULL, 'MOCK00000002', NULL, 'MOCKMF001',
    'MOCK Balanced Fund - Direct', 'DIRECT', 'Hybrid Fund', NULL, NULL, 0.2500,
    'EQUITY_FUND', false, NULL, true, '2026-12-01 00:00:00+05:30'
  ),
  (
    'f0000000-0000-4000-8000-000000000013',
    'FD', 'MOCK_FIXED_DEPOSIT', NULL, NULL, NULL,
    'MOCK Demo Fixed Deposit', NULL, NULL, NULL, NULL, NULL,
    'SLAB', true, 'f0000000-0000-4000-8000-000000000004', true, NULL
  )
ON CONFLICT (instrument_id) DO NOTHING;

INSERT INTO instrument_alias (instrument_alias_id, instrument_id, alias_norm, source)
VALUES (
  'f0000000-0000-4000-8000-000000000014',
  'f0000000-0000-4000-8000-000000000011',
  'MOCK INDUSTRIES', 'BROKER'
) ON CONFLICT (instrument_alias_id) DO NOTHING;

INSERT INTO instrument_theme (instrument_id, theme_id, exposure_pct)
VALUES (
  'f0000000-0000-4000-8000-000000000011',
  'f0000000-0000-4000-8000-000000000010', 65.00
) ON CONFLICT (instrument_id, theme_id) DO NOTHING;

INSERT INTO fund_holding (fund_id, as_of, stock_id, weight_pct)
VALUES (
  'f0000000-0000-4000-8000-000000000012',
  '2026-11-30', 'f0000000-0000-4000-8000-000000000011', 12.5000
) ON CONFLICT (fund_id, as_of, stock_id) DO NOTHING;

INSERT INTO market_index (
  market_index_id, code, name, kind, is_benchmark, provider_ref
) VALUES (
  'f0000000-0000-4000-8000-000000000015',
  'mock_nifty_demo', 'MOCK Demo Index', 'BROAD', true, 'mock-provider'
) ON CONFLICT (market_index_id) DO NOTHING;

INSERT INTO index_value (index_id, value_date, close)
VALUES (
  'f0000000-0000-4000-8000-000000000015', '2026-12-27', 12345.670000
) ON CONFLICT (index_id, value_date) DO NOTHING;

INSERT INTO index_constituent (index_id, as_of, instrument_id, weight_pct)
VALUES (
  'f0000000-0000-4000-8000-000000000015',
  '2026-12-27', 'f0000000-0000-4000-8000-000000000011', 5.0000
) ON CONFLICT (index_id, as_of, instrument_id) DO NOTHING;

INSERT INTO price_history (instrument_id, price_date, close, adj_close, source)
VALUES
  ('f0000000-0000-4000-8000-000000000011', '2026-12-27', 125.500000, 125.500000, 'MOCK'),
  ('f0000000-0000-4000-8000-000000000012', '2026-12-27', 200.000000, 200.000000, 'MOCK')
ON CONFLICT (instrument_id, price_date) DO NOTHING;

INSERT INTO latest_price (instrument_id, price, prev_close, as_of, source)
VALUES
  ('f0000000-0000-4000-8000-000000000011',
   125.500000, 124.000000, '2026-12-28 15:00:00+05:30', 'MOCK'),
  ('f0000000-0000-4000-8000-000000000012',
   200.000000, 198.000000, '2026-12-28 15:00:00+05:30', 'MOCK')
ON CONFLICT (instrument_id) DO NOTHING;

INSERT INTO latest_index_value (index_id, value, prev_close, as_of)
VALUES (
  'f0000000-0000-4000-8000-000000000015',
  12345.670000, 12300.000000, '2026-12-28 15:00:00+05:30'
) ON CONFLICT (index_id) DO NOTHING;

INSERT INTO corporate_action (
  corporate_action_id, instrument_id, action_type, ex_date,
  amount_per_unit, source
) VALUES (
  'f0000000-0000-4000-8000-000000000042',
  'f0000000-0000-4000-8000-000000000011',
  'DIVIDEND', '2026-12-15', 1.250000, 'MOCK'
) ON CONFLICT (corporate_action_id) DO NOTHING;

INSERT INTO market_holiday (holiday_date, exchange, description)
VALUES ('2099-12-31', 'MOCK', 'MOCK fixture holiday')
ON CONFLICT (holiday_date) DO NOTHING;

INSERT INTO price_sync_run (
  price_sync_run_id, job_type, provider, scheduled_for, started_at,
  finished_at, status, instruments_total, instruments_ok, error_message
) VALUES (
  'f0000000-0000-4000-8000-000000000041',
  'HISTORY_BACKFILL', 'MOCK', '2026-12-27 18:00:00+05:30',
  '2026-12-27 18:00:00+05:30', '2026-12-27 18:00:05+05:30',
  'SUCCEEDED', 1, 1, NULL
) ON CONFLICT (price_sync_run_id) DO NOTHING;

-- Portfolios, uploads, holdings and transactions
INSERT INTO portfolio (portfolio_id, owner_id, name, is_default)
VALUES
  ('f0000000-0000-4000-8000-000000000016',
   'f0000000-0000-4000-8000-000000000003', 'MOCK Investor One Portfolio', true),
  ('f0000000-0000-4000-8000-000000000017',
   'f0000000-0000-4000-8000-000000000004', 'MOCK Investor Two Portfolio', true)
ON CONFLICT (portfolio_id) DO NOTHING;

INSERT INTO column_mapping_template (
  column_mapping_template_id, owner_user_id, name, header_signature, mapping
) VALUES (
  'f0000000-0000-4000-8000-000000000027',
  'f0000000-0000-4000-8000-000000000003',
  'MOCK Statement Mapping', 'mock-header-signature-v1',
  '{"symbol":"Symbol","quantity":"Units","avgCost":"Average Cost"}'::jsonb
) ON CONFLICT (column_mapping_template_id) DO NOTHING;

INSERT INTO upload (
  upload_id, portfolio_id, uploaded_by, source_type, original_filename,
  content_type, size_bytes, sha256, status, progress_pct, template_id,
  statement_date, rows_total, rows_matched, rows_needs_review, rows_skipped,
  holdings_added, holdings_updated, created_at, parsed_at, imported_at,
  file_delete_after
) VALUES (
  'f0000000-0000-4000-8000-000000000028',
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000003',
  'GENERIC_TABULAR', 'mock_statement.csv', 'text/csv', 1024,
  '0000000000000000000000000000000000000000000000000000000000000001',
  'IMPORTED', 100, 'f0000000-0000-4000-8000-000000000027',
  '2026-12-27', 1, 1, 0, 0, 1, 0,
  '2026-12-27 17:00:00+05:30', '2026-12-27 17:00:10+05:30',
  '2026-12-27 17:01:00+05:30', '2026-12-28 17:01:00+05:30'
) ON CONFLICT (upload_id) DO NOTHING;

INSERT INTO parsed_row (
  parsed_row_id, upload_id, row_no, raw, row_kind, isin, symbol, name,
  folio_or_account, quantity, avg_cost, invested_amount, market_value,
  match_status, match_method, match_confidence, instrument_id
) VALUES (
  'f0000000-0000-4000-8000-000000000029',
  'f0000000-0000-4000-8000-000000000028',
  1, '{"mock":true,"symbol":"MOCKCO","quantity":"6"}'::jsonb,
  'HOLDING', 'MOCK00000001', 'MOCKCO', 'MOCK Industries Ltd',
  'MOCK-DEMAT-01', 6.00000000, 100.000000, 600.00, 753.00,
  'MATCHED', 'SYMBOL', 0.990, 'f0000000-0000-4000-8000-000000000011'
) ON CONFLICT (parsed_row_id) DO NOTHING;

INSERT INTO holding (
  holding_id, portfolio_id, instrument_id, folio_or_account, quantity,
  avg_cost, invested_amount, first_acquired, cost_basis, source,
  last_upload_id, last_statement_date
) VALUES
  (
    'f0000000-0000-4000-8000-000000000018',
    'f0000000-0000-4000-8000-000000000016',
    'f0000000-0000-4000-8000-000000000011',
    'MOCK-DEMAT-01', 6.00000000, 100.000000, 600.00, '2026-06-01',
    'LOTS', 'IMPORT', 'f0000000-0000-4000-8000-000000000028', '2026-12-27'
  ),
  (
    'f0000000-0000-4000-8000-000000000019',
    'f0000000-0000-4000-8000-000000000016',
    'f0000000-0000-4000-8000-000000000012',
    'MOCK-FOLIO-01', 5.00000000, 200.000000, 1000.00, '2026-07-01',
    'MANUAL', 'MANUAL', NULL, NULL
  ),
  (
    'f0000000-0000-4000-8000-000000000020',
    'f0000000-0000-4000-8000-000000000017',
    'f0000000-0000-4000-8000-000000000013',
    'MOCK-FD-01', 1.00000000, 10000.000000, 10000.00, '2026-04-01',
    'MANUAL', 'MANUAL', NULL, NULL
  )
ON CONFLICT (holding_id) DO NOTHING;

INSERT INTO fixed_income_detail (
  holding_id, issuer, principal, rate_pct, compounding, payout,
  start_date, maturity_date
) VALUES (
  'f0000000-0000-4000-8000-000000000020',
  'MOCK Demo Bank', 10000.00, 7.250, 'YEARLY', 'CUMULATIVE',
  '2026-04-01', '2029-04-01'
) ON CONFLICT (holding_id) DO NOTHING;

INSERT INTO txn (
  txn_id, portfolio_id, holding_id, txn_type, trade_date, quantity,
  price, amount, charges, source, upload_id, dedupe_key, note, created_by
) VALUES
  (
    'f0000000-0000-4000-8000-000000000021',
    'f0000000-0000-4000-8000-000000000016',
    'f0000000-0000-4000-8000-000000000018',
    'BUY', '2026-06-01', 10.00000000, 100.000000, 1000.00, 0.00,
    'IMPORT', 'f0000000-0000-4000-8000-000000000028',
    'mock-txn-stock-buy-v1', 'MOCK initial stock purchase',
    'f0000000-0000-4000-8000-000000000003'
  ),
  (
    'f0000000-0000-4000-8000-000000000022',
    'f0000000-0000-4000-8000-000000000016',
    'f0000000-0000-4000-8000-000000000018',
    'SELL', '2026-10-01', 4.00000000, 110.000000, 440.00, 0.00,
    'MANUAL', NULL, 'mock-txn-stock-sell-v1', 'MOCK partial stock sale',
    'f0000000-0000-4000-8000-000000000003'
  ),
  (
    'f0000000-0000-4000-8000-000000000023',
    'f0000000-0000-4000-8000-000000000016',
    'f0000000-0000-4000-8000-000000000019',
    'BUY', '2026-07-01', 5.00000000, 200.000000, 1000.00, 0.00,
    'MANUAL', NULL,
    'mock-txn-fund-buy-v1', 'MOCK fund purchase',
    'f0000000-0000-4000-8000-000000000003'
  ),
  (
    'f0000000-0000-4000-8000-000000000024',
    'f0000000-0000-4000-8000-000000000017',
    'f0000000-0000-4000-8000-000000000020',
    'OPENING_BALANCE', '2026-04-01', 1.00000000, 10000.000000, 10000.00, 0.00,
    'MANUAL', NULL, 'mock-txn-fd-opening-v1', 'MOCK fixed-deposit opening balance',
    'f0000000-0000-4000-8000-000000000004'
  )
ON CONFLICT (txn_id) DO NOTHING;

INSERT INTO tax_lot (
  tax_lot_id, holding_id, buy_txn_id, acquired_date,
  quantity_original, quantity_open, cost_per_unit, long_term_on
) VALUES (
  'f0000000-0000-4000-8000-000000000025',
  'f0000000-0000-4000-8000-000000000018',
  'f0000000-0000-4000-8000-000000000021',
  '2026-06-01', 10.00000000, 6.00000000, 100.000000, '2027-06-01'
) ON CONFLICT (tax_lot_id) DO NOTHING;

INSERT INTO realised_gain (
  realised_gain_id, portfolio_id, holding_id, sell_txn_id, lot_id,
  quantity, proceeds, cost, gain, term, financial_year
) VALUES (
  'f0000000-0000-4000-8000-000000000026',
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000018',
  'f0000000-0000-4000-8000-000000000022',
  'f0000000-0000-4000-8000-000000000025',
  4.00000000, 440.00, 400.00, 40.00, 'SHORT', '2026-27'
) ON CONFLICT (realised_gain_id) DO NOTHING;

INSERT INTO portfolio_value_daily (
  portfolio_id, value_date, market_value, invested_amount, net_flow
) VALUES
  ('f0000000-0000-4000-8000-000000000016', '2026-12-27', 1753.00, 1600.00, 0.00),
  ('f0000000-0000-4000-8000-000000000017', '2026-12-27', 10120.00, 10000.00, 0.00)
ON CONFLICT (portfolio_id, value_date) DO NOTHING;

-- Goals and portfolio analysis
INSERT INTO projection_setting (
  portfolio_id, monthly_sip, years_ahead, real_terms, inflation_pct
) VALUES
  ('f0000000-0000-4000-8000-000000000016', 5000.00, 10, false, 6.00),
  ('f0000000-0000-4000-8000-000000000017', 2500.00,  8, true,  5.50)
ON CONFLICT (portfolio_id) DO NOTHING;

INSERT INTO goal (goal_id, portfolio_id, name, target_amount, target_year)
VALUES (
  'f0000000-0000-4000-8000-000000000030',
  'f0000000-0000-4000-8000-000000000016',
  'MOCK Education Goal', 2500000.00, 2035
) ON CONFLICT (goal_id) DO NOTHING;

INSERT INTO tax_rule_set (
  tax_rule_set_id, financial_year, version, status, rules, notes, created_by
) VALUES (
  'f0000000-0000-4000-8000-000000000031',
  '2026-27', 999, 'DRAFT',
  '{"mock":true,"equity":{"shortTermRatePct":20,"longTermRatePct":12.5}}'::jsonb,
  'MOCK tax rules for demo only',
  'f0000000-0000-4000-8000-000000000001'
) ON CONFLICT (tax_rule_set_id) DO NOTHING;

INSERT INTO deep_lens_run (
  deep_lens_run_id, portfolio_id, mode, trigger_type, triggered_by,
  tax_rule_set_id, status, holdings_checked, summary, assumptions,
  ai_provider, ai_fallback_used, created_at, started_at, finished_at
) VALUES (
  'f0000000-0000-4000-8000-000000000032',
  'f0000000-0000-4000-8000-000000000016',
  'BASIC', 'USER', 'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000031',
  'SUCCEEDED', 2,
  '{"mock":true,"possibleTaxSaving":0,"themesBelowMarket":["mock_growth"]}'::jsonb,
  '{"mock":true,"taxRuleSet":"2026-27 v999"}'::jsonb,
  'MOCK', false, '2026-12-27 18:00:00+05:30',
  '2026-12-27 18:00:01+05:30', '2026-12-27 18:00:03+05:30'
) ON CONFLICT (deep_lens_run_id) DO NOTHING;

INSERT INTO insight (
  insight_id, run_id, portfolio_id, category, insight_type, fingerprint,
  title, detail, why_text, why_source, metrics, impact_amount, rank
) VALUES (
  'f0000000-0000-4000-8000-000000000033',
  'f0000000-0000-4000-8000-000000000032',
  'f0000000-0000-4000-8000-000000000016',
  'GAIN', 'FEE_COST', 'mock:fee-cost:fund-001',
  'MOCK: Review fund costs',
  'MOCK fixture insight for the demo fund.',
  'This sample insight demonstrates an advisor review workflow.',
  'TEMPLATE', '{"mock":true,"annualFeeEstimate":12.50}'::jsonb,
  12.50, 1
) ON CONFLICT (insight_id) DO NOTHING;

INSERT INTO insight_holding (insight_id, holding_id)
VALUES (
  'f0000000-0000-4000-8000-000000000033',
  'f0000000-0000-4000-8000-000000000019'
) ON CONFLICT (insight_id, holding_id) DO NOTHING;

-- Advisor workspace and audit trail
INSERT INTO suggestion (
  suggestion_id, link_id, advisor_id, investor_id, portfolio_id, insight_id,
  advisor_ria_number, advisor_firm_name, title, reasoning, holding_refs,
  status, sent_at, expires_at
) VALUES (
  'f0000000-0000-4000-8000-000000000034',
  'f0000000-0000-4000-8000-000000000008',
  'f0000000-0000-4000-8000-000000000002',
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000033',
  'INA000000001', 'MOCK Advisory Partners',
  'MOCK: Review annual fund costs',
  'MOCK demo suggestion linked to a sample insight.',
  '[{"holdingId":"f0000000-0000-4000-8000-000000000019","instrumentName":"MOCK Balanced Fund - Direct"}]'::jsonb,
  'WAITING', '2026-12-27 18:05:00+05:30', '2027-01-26 18:05:00+05:30'
) ON CONFLICT (suggestion_id) DO NOTHING;

INSERT INTO advisor_note (
  advisor_note_id, advisor_id, investor_id, link_id, body, visibility, note_date
) VALUES (
  'f0000000-0000-4000-8000-000000000035',
  'f0000000-0000-4000-8000-000000000002',
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000008',
  'MOCK note: review the sample fund allocation at the next meeting.',
  'SHARED', '2026-12-27'
) ON CONFLICT (advisor_note_id) DO NOTHING;

INSERT INTO portfolio_alert (
  portfolio_alert_id, portfolio_id, alert_type, severity, title,
  fingerprint, insight_id
) VALUES (
  'f0000000-0000-4000-8000-000000000036',
  'f0000000-0000-4000-8000-000000000016',
  'RISK', 'INFO', 'MOCK: Sample portfolio review',
  'mock:portfolio-review:investor-one',
  'f0000000-0000-4000-8000-000000000033'
) ON CONFLICT (portfolio_alert_id) DO NOTHING;

INSERT INTO activity_log (
  actor_user_id, actor_role, actor_ria_number, subject_investor_id,
  link_id, action, entity_type, entity_id, summary, details, ip_address, request_id
)
SELECT
  'f0000000-0000-4000-8000-000000000002', 'ADVISOR', 'INA000000001',
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000008',
  'MOCK_DATA_LOAD', 'MOCK_FIXTURE', 'f0000000-0000-4000-8000-000000000032',
  '[MOCK] Loaded schema-1 demo fixture',
  '{"mock":true,"fixture":"schema-1"}'::jsonb, '192.0.2.12', 'mock-fixture-v1'
WHERE NOT EXISTS (
  SELECT 1 FROM activity_log WHERE request_id = 'mock-fixture-v1'
);

-- Notifications, jobs and account settings
INSERT INTO notification (
  notification_id, user_id, type, title, body, link_path, created_at
) VALUES (
  'f0000000-0000-4000-8000-000000000037',
  'f0000000-0000-4000-8000-000000000003',
  'DEEP_LENS_INSIGHTS', 'MOCK: Demo insights are ready',
  'This notification belongs to the mock fixture.',
  '/deep-lens#mock-insight', '2026-12-27 18:10:00+05:30'
) ON CONFLICT (notification_id) DO NOTHING;

INSERT INTO notification_preference (user_id, type, channel, enabled)
VALUES (
  'f0000000-0000-4000-8000-000000000003',
  'DEEP_LENS_INSIGHTS', 'IN_APP', true
) ON CONFLICT (user_id, type, channel) DO NOTHING;

INSERT INTO message_delivery (
  message_delivery_id, user_id, to_address, channel, template_code,
  template_params, status, attempts
) VALUES (
  'f0000000-0000-4000-8000-000000000038',
  'f0000000-0000-4000-8000-000000000003',
  'mock.investor1@example.test', 'EMAIL', 'mock_demo_notice',
  '{"mock":true}'::jsonb, 'SUPPRESSED', 0
) ON CONFLICT (message_delivery_id) DO NOTHING;

INSERT INTO job (
  job_id, job_type, payload, dedupe_key, status, run_at,
  attempts, max_attempts, last_error, created_at, finished_at
) VALUES (
  'f0000000-0000-4000-8000-000000000039',
  'MOCK_DEMO_TASK', '{"mock":true,"fixture":"schema-1"}'::jsonb,
  'mock-schema-1-demo-task', 'SUCCEEDED',
  '2026-12-27 18:00:00+05:30', 1, 1, NULL,
  '2026-12-27 18:00:00+05:30', '2026-12-27 18:00:01+05:30'
) ON CONFLICT (job_id) DO NOTHING;

INSERT INTO shedlock (name, lock_until, locked_at, locked_by)
VALUES (
  'mock_schema_1_demo_job',
  TIMESTAMP '2026-12-27 18:00:00',
  TIMESTAMP '2026-12-27 17:59:00',
  'MOCK demo worker'
) ON CONFLICT (name) DO NOTHING;

INSERT INTO app_setting (key, value, description, updated_by)
VALUES (
  'mock.fixture.enabled', 'true'::jsonb, 'MOCK fixture marker',
  'f0000000-0000-4000-8000-000000000001'
) ON CONFLICT (key) DO NOTHING;

INSERT INTO account_request (
  account_request_id, user_id, request_type, status, export_key,
  requested_at, due_by, completed_at
) VALUES (
  'f0000000-0000-4000-8000-000000000040',
  'f0000000-0000-4000-8000-000000000004',
  'EXPORT', 'COMPLETED', 'mock/exports/investor-two.zip',
  '2026-12-20 10:00:00+05:30', '2027-01-19 10:00:00+05:30',
  '2026-12-20 10:05:00+05:30'
) ON CONFLICT (account_request_id) DO NOTHING;

COMMIT;
