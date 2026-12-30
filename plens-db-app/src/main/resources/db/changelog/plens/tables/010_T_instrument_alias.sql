SET search_path TO plens;

-- Alternative names seen in statements, used by the matcher (FR-2.5).
CREATE TABLE instrument_alias (
  instrument_alias_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  alias_norm     text NOT NULL,                       -- upper-cased, punctuation stripped
  source         text NOT NULL CHECK (source IN ('AMFI','BROKER','USER_FIX','ADMIN')),
  UNIQUE (alias_norm, instrument_id)
);

CREATE INDEX ix_alias_norm ON instrument_alias (alias_norm);
