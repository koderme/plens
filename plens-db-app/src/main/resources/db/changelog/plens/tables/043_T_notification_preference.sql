SET search_path TO plens;

CREATE TABLE notification_preference (
  user_id    uuid NOT NULL REFERENCES app_user(app_user_id) ON DELETE CASCADE,
  type       text NOT NULL,
  channel    text NOT NULL CHECK (channel IN ('IN_APP','EMAIL','SMS','WHATSAPP')),
  enabled    boolean NOT NULL,
  PRIMARY KEY (user_id, type, channel)
);
