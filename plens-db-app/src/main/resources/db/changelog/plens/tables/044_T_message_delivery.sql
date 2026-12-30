SET search_path TO plens;

-- Outbound email/SMS/WhatsApp, sent by the worker.
CREATE TABLE message_delivery (
  message_delivery_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             uuid REFERENCES app_user(app_user_id) ON DELETE SET NULL,
  to_address          text NOT NULL,                  -- email or E.164
  channel             text NOT NULL CHECK (channel IN ('EMAIL','SMS','WHATSAPP')),
  template_code       text NOT NULL,
  template_params     jsonb NOT NULL DEFAULT '{}',
  status              text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','SENT','FAILED','BOUNCED','SUPPRESSED')),
  attempts            int NOT NULL DEFAULT 0,
  provider_message_id text,
  last_error          text,
  created_at          timestamptz NOT NULL DEFAULT now(),
  sent_at             timestamptz
);

CREATE INDEX ix_delivery_pending ON message_delivery (created_at) WHERE status = 'PENDING';
