SET search_path TO plens;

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

INSERT INTO theme (code, name, sort_order) VALUES
  ('AI_DATA_CENTRES', 'AI and data centres', 1),
  ('EV',              'Electric vehicles',   2),
  ('RENEWABLES',      'Renewables',          3),
  ('DEFENCE',         'Defence',             4),
  ('HEALTHCARE',      'Healthcare',          5);
