SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 9. Activity log (append-only)                               (FR-9.7, FR-10.6, NFR-13)
-- -----------------------------------------------------------------------------

CREATE TABLE activity_log (
  activity_log_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  occurred_at      timestamptz NOT NULL DEFAULT now(),
  actor_user_id    uuid,                              -- no FK: the log outlives deleted accounts
  actor_role       text NOT NULL CHECK (actor_role IN ('INVESTOR','ADVISOR','ADMIN','SYSTEM')),
  actor_ria_number text,
  subject_investor_id uuid,                           -- whose portfolio was acted on
  link_id          uuid,
  action           text NOT NULL,                     -- e.g. UPLOAD_STATEMENT, EDIT_HOLDING, RUN_DEEP_LENS, SEND_SUGGESTION, ACCESS_CHANGED
  entity_type      text,
  entity_id        uuid,
  summary          text NOT NULL,                     -- human-readable line shown in the activity lists
  details          jsonb,
  ip_address       inet,
  request_id       text
);

CREATE INDEX ix_activity_subject ON activity_log (subject_investor_id, occurred_at DESC);

CREATE INDEX ix_activity_link ON activity_log (link_id, occurred_at DESC);

CREATE INDEX ix_activity_actor ON activity_log (actor_user_id, occurred_at DESC);

CREATE TRIGGER trg_activity_no_update BEFORE UPDATE OR DELETE ON activity_log FOR EACH ROW EXECUTE FUNCTION forbid_audit_change();
