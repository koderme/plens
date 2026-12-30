SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 10. Notifications                                           (FR-12.x)
-- -----------------------------------------------------------------------------

CREATE TABLE notification (
  notification_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  type        text NOT NULL CHECK (type IN (
                'IMPORT_FINISHED','IMPORT_FAILED','NEW_SUGGESTION','SUGGESTION_ANSWERED','ACCESS_REQUEST',
                'ACCESS_CHANGED','INVITE_ACCEPTED','DEEP_LENS_INSIGHTS','ADVISOR_VERIFIED','WEEKLY_DIGEST','SECURITY')),
  title       text NOT NULL,
  body        text,
  link_path   text,                                   -- in-app route, e.g. /deep-lens#insight-…
  read_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_notification_unread ON notification (user_id, created_at DESC) WHERE read_at IS NULL;

CREATE INDEX ix_notification_user ON notification (user_id, created_at DESC);
