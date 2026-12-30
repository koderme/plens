SET search_path TO plens;

-- Prevents two worker pods from running the same scheduled job (ShedLock layout).
CREATE TABLE shedlock (
  name        varchar(64) PRIMARY KEY,
  lock_until  timestamp NOT NULL,
  locked_at   timestamp NOT NULL,
  locked_by   varchar(255) NOT NULL
);
