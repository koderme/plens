SET search_path TO plens;

CREATE TABLE account_request (
  account_request_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       uuid NOT NULL REFERENCES app_user(app_user_id),
  request_type  text NOT NULL CHECK (request_type IN ('EXPORT','DELETE')),
  status        text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','PROCESSING','COMPLETED','CANCELLED','FAILED')),
  export_key    text,                                 -- S3 key of the export zip; link expires in 7 days
  requested_at  timestamptz NOT NULL DEFAULT now(),
  due_by        timestamptz NOT NULL,                 -- delete: requested_at + 30 days (FR-14.2)
  completed_at  timestamptz
);

CREATE INDEX ix_account_request_open ON account_request (due_by) WHERE status IN ('PENDING','PROCESSING');
