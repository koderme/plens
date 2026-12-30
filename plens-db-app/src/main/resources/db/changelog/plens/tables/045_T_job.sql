SET search_path TO plens;

-- -----------------------------------------------------------------------------
-- 11. Background jobs (Postgres-backed queue, see design/README.md D-12)
-- -----------------------------------------------------------------------------

CREATE TABLE job (
  job_id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_type       text NOT NULL,                       -- PARSE_UPLOAD, IMPORT_UPLOAD, RUN_DEEP_LENS, SEND_MESSAGE, BACKFILL_HISTORY, ...
  payload        jsonb NOT NULL,
  dedupe_key     text,                                -- prevents two queued jobs for the same thing
  status         text NOT NULL DEFAULT 'QUEUED' CHECK (status IN ('QUEUED','RUNNING','SUCCEEDED','FAILED','DEAD')),
  priority       int NOT NULL DEFAULT 5,              -- lower runs first; user-facing parse = 1
  run_at         timestamptz NOT NULL DEFAULT now(),
  attempts       int NOT NULL DEFAULT 0,
  max_attempts   int NOT NULL DEFAULT 5,
  locked_by      text,
  locked_until   timestamptz,
  last_error     text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  finished_at    timestamptz
);

-- Workers claim with: SELECT … WHERE status='QUEUED' AND run_at<=now() ORDER BY priority, run_at FOR UPDATE SKIP LOCKED LIMIT n
CREATE INDEX ix_job_ready ON job (priority, run_at) WHERE status = 'QUEUED';

CREATE INDEX ix_job_stuck ON job (locked_until) WHERE status = 'RUNNING';

CREATE UNIQUE INDEX ux_job_dedupe ON job (job_type, dedupe_key) WHERE dedupe_key IS NOT NULL AND status IN ('QUEUED','RUNNING');
