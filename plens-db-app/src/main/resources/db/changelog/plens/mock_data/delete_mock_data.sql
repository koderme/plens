SET search_path TO plens;

-- Deletes only rows created by insert_mock_data.sql.
-- activity_log and suggestion are protected audit records; this script uses
-- the schema's explicit purge exception and requires pl_audit_purge membership.

BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pl_audit_purge') THEN
    RAISE EXCEPTION 'Mock cleanup requires the pl_audit_purge role to exist';
  END IF;
  IF NOT pg_has_role(current_user, 'pl_audit_purge', 'MEMBER') THEN
    RAISE EXCEPTION 'Mock cleanup requires membership in pl_audit_purge';
  END IF;
END
$$;

SET LOCAL portfolio_lens.allow_audit_purge = 'on';

-- Dependent account and delivery records
DELETE FROM account_request
WHERE account_request_id = 'f0000000-0000-4000-8000-000000000040';

DELETE FROM app_setting
WHERE key = 'mock.fixture.enabled';

DELETE FROM shedlock
WHERE name = 'mock_schema_1_demo_job';

DELETE FROM job
WHERE job_id = 'f0000000-0000-4000-8000-000000000039';

DELETE FROM message_delivery
WHERE message_delivery_id = 'f0000000-0000-4000-8000-000000000038';

DELETE FROM notification_preference
WHERE user_id = 'f0000000-0000-4000-8000-000000000003'
  AND type = 'DEEP_LENS_INSIGHTS'
  AND channel = 'IN_APP';

DELETE FROM notification
WHERE notification_id = 'f0000000-0000-4000-8000-000000000037';

-- Audit/workspace rows (purge role required by schema triggers)
DELETE FROM activity_log
WHERE request_id = 'mock-fixture-v1'
  AND action = 'MOCK_DATA_LOAD';

DELETE FROM portfolio_alert
WHERE portfolio_alert_id = 'f0000000-0000-4000-8000-000000000036';

DELETE FROM advisor_note
WHERE advisor_note_id = 'f0000000-0000-4000-8000-000000000035';

DELETE FROM suggestion
WHERE suggestion_id = 'f0000000-0000-4000-8000-000000000034';

DELETE FROM insight_holding
WHERE insight_id = 'f0000000-0000-4000-8000-000000000033'
  AND holding_id = 'f0000000-0000-4000-8000-000000000019';

DELETE FROM insight
WHERE insight_id = 'f0000000-0000-4000-8000-000000000033';

DELETE FROM deep_lens_run
WHERE deep_lens_run_id = 'f0000000-0000-4000-8000-000000000032';

DELETE FROM tax_rule_set
WHERE tax_rule_set_id = 'f0000000-0000-4000-8000-000000000031';

-- Portfolio transactions and uploads
DELETE FROM realised_gain
WHERE realised_gain_id = 'f0000000-0000-4000-8000-000000000026';

DELETE FROM tax_lot
WHERE tax_lot_id = 'f0000000-0000-4000-8000-000000000025';

DELETE FROM txn
WHERE txn_id IN (
  'f0000000-0000-4000-8000-000000000021',
  'f0000000-0000-4000-8000-000000000022',
  'f0000000-0000-4000-8000-000000000023',
  'f0000000-0000-4000-8000-000000000024'
);

DELETE FROM fixed_income_detail
WHERE holding_id = 'f0000000-0000-4000-8000-000000000020';

DELETE FROM parsed_row
WHERE parsed_row_id = 'f0000000-0000-4000-8000-000000000029';

DELETE FROM upload
WHERE upload_id = 'f0000000-0000-4000-8000-000000000028';

DELETE FROM column_mapping_template
WHERE column_mapping_template_id = 'f0000000-0000-4000-8000-000000000027';

DELETE FROM portfolio_value_daily
WHERE portfolio_id IN (
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000017'
);

DELETE FROM goal
WHERE goal_id = 'f0000000-0000-4000-8000-000000000030';

DELETE FROM projection_setting
WHERE portfolio_id IN (
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000017'
);

DELETE FROM holding
WHERE holding_id IN (
  'f0000000-0000-4000-8000-000000000018',
  'f0000000-0000-4000-8000-000000000019',
  'f0000000-0000-4000-8000-000000000020'
);

DELETE FROM portfolio
WHERE portfolio_id IN (
  'f0000000-0000-4000-8000-000000000016',
  'f0000000-0000-4000-8000-000000000017'
);

-- Market data and instrument relationships
DELETE FROM price_sync_run
WHERE price_sync_run_id = 'f0000000-0000-4000-8000-000000000041';

DELETE FROM corporate_action
WHERE corporate_action_id = 'f0000000-0000-4000-8000-000000000042';

DELETE FROM latest_price
WHERE instrument_id IN (
  'f0000000-0000-4000-8000-000000000011',
  'f0000000-0000-4000-8000-000000000012'
);

DELETE FROM price_history
WHERE instrument_id IN (
  'f0000000-0000-4000-8000-000000000011',
  'f0000000-0000-4000-8000-000000000012'
);

DELETE FROM latest_index_value
WHERE index_id = 'f0000000-0000-4000-8000-000000000015';

DELETE FROM index_constituent
WHERE index_id = 'f0000000-0000-4000-8000-000000000015';

DELETE FROM index_value
WHERE index_id = 'f0000000-0000-4000-8000-000000000015';

DELETE FROM fund_holding
WHERE fund_id = 'f0000000-0000-4000-8000-000000000012'
  AND stock_id = 'f0000000-0000-4000-8000-000000000011';

DELETE FROM instrument_theme
WHERE instrument_id = 'f0000000-0000-4000-8000-000000000011'
  AND theme_id = 'f0000000-0000-4000-8000-000000000010';

DELETE FROM instrument_alias
WHERE instrument_alias_id = 'f0000000-0000-4000-8000-000000000014';

DELETE FROM market_holiday
WHERE holiday_date = '2099-12-31'
  AND exchange = 'MOCK';

DELETE FROM market_index
WHERE market_index_id = 'f0000000-0000-4000-8000-000000000015';

DELETE FROM theme
WHERE theme_id = 'f0000000-0000-4000-8000-000000000010';

DELETE FROM instrument
WHERE instrument_id IN (
  'f0000000-0000-4000-8000-000000000011',
  'f0000000-0000-4000-8000-000000000012',
  'f0000000-0000-4000-8000-000000000013'
);

-- Users are last because every other fixture area refers to them.
DELETE FROM advisor_client_link
WHERE advisor_client_link_id IN (
  'f0000000-0000-4000-8000-000000000008',
  'f0000000-0000-4000-8000-000000000009'
);

DELETE FROM advisor_profile
WHERE user_id = 'f0000000-0000-4000-8000-000000000002';

DELETE FROM investor_profile
WHERE user_id IN (
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000004'
);

DELETE FROM consent_record
WHERE consent_record_id = 'f0000000-0000-4000-8000-000000000007';

DELETE FROM one_time_token
WHERE one_time_token_id = 'f0000000-0000-4000-8000-000000000006';

DELETE FROM refresh_token
WHERE refresh_token_id = 'f0000000-0000-4000-8000-000000000005';

DELETE FROM app_user
WHERE app_user_id IN (
  'f0000000-0000-4000-8000-000000000003',
  'f0000000-0000-4000-8000-000000000004'
);

DELETE FROM app_user
WHERE app_user_id = 'f0000000-0000-4000-8000-000000000002';

DELETE FROM app_user
WHERE app_user_id = 'f0000000-0000-4000-8000-000000000001';

COMMIT;
