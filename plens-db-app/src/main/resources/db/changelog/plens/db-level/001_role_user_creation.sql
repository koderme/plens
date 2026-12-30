
/*
-- execute file in psql
  1. type psql
  2. enter db, user=postgres, admin1974
  3. \i D:/temp/001_role_user_creation.sql
*/

-- roles and users don't belong to any db

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_role_ro') THEN
    EXECUTE 'CREATE ROLE plens_role_ro NOLOGIN';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_role_rw') THEN
    EXECUTE 'CREATE ROLE plens_role_rw NOLOGIN';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_role_admin') THEN
    EXECUTE 'CREATE ROLE plens_role_admin NOLOGIN';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_user_ro') THEN
    EXECUTE format('CREATE USER %I WITH PASSWORD %L', 'plens_user_ro', 'admin1974');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_user_rw') THEN
    EXECUTE format('CREATE USER %I WITH PASSWORD %L', 'plens_user_rw', 'admin1974');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'plens_user_admin') THEN
    EXECUTE format('CREATE USER %I WITH PASSWORD %L', 'plens_user_admin', 'admin1974');
  END IF;
END;
$$;


/*
drop role plens_role_ro;
drop role plens_role_rw;
drop role plens_role_admin;
drop user plens_user_ro;
drop user plens_user_rw;
drop user plens_user_admin;
*/