SET search_path TO plens;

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
