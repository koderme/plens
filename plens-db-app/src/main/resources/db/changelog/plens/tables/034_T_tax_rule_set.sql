SET search_path TO plens;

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
