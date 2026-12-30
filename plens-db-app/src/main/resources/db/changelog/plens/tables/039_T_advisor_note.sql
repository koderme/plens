SET search_path TO plens;

CREATE TABLE advisor_note (
  advisor_note_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advisor_id   uuid NOT NULL REFERENCES app_user(app_user_id),
  investor_id  uuid NOT NULL REFERENCES app_user(app_user_id),
  link_id      uuid NOT NULL REFERENCES advisor_client_link(advisor_client_link_id),
  body         text NOT NULL,
  visibility   text NOT NULL CHECK (visibility IN ('PRIVATE','SHARED')),
  note_date    date NOT NULL DEFAULT CURRENT_DATE,
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_note_advisor_investor ON advisor_note (advisor_id, investor_id, note_date DESC);

CREATE INDEX ix_note_shared ON advisor_note (investor_id) WHERE visibility = 'SHARED';

CREATE TRIGGER trg_note_updated BEFORE UPDATE ON advisor_note FOR EACH ROW EXECUTE FUNCTION set_updated_at();
