SET search_path TO plens;

CREATE TABLE investor_profile (
  user_id                     uuid PRIMARY KEY REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  concentration_threshold_pct numeric(5,2),          -- overrides app_setting default (FR-5.5)
  default_benchmark_code      text,
  created_at                  timestamptz NOT NULL DEFAULT now(),
  updated_at                  timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_investor_profile_updated BEFORE UPDATE ON investor_profile FOR EACH ROW EXECUTE FUNCTION set_updated_at();
