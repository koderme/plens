SET search_path TO plens;

CREATE TABLE corporate_action (
  corporate_action_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  action_type    text NOT NULL CHECK (action_type IN ('SPLIT','BONUS','DIVIDEND','MERGER','DEMERGER')),
  ex_date        date NOT NULL,
  ratio_from     numeric(12,4),                       -- split 1:5 → from 1, to 5
  ratio_to       numeric(12,4),
  amount_per_unit numeric(20,6),                      -- dividend
  applied_at     timestamptz,                         -- when holdings were adjusted (FR-13.6)
  source         text NOT NULL,
  UNIQUE (instrument_id, action_type, ex_date)
);
