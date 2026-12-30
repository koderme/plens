SET search_path TO plens;

-- ro role
GRANT USAGE ON SCHEMA plens TO plens_role_ro;
GRANT SELECT ON ALL TABLES IN SCHEMA plens TO plens_role_ro;
GRANT plens_role_ro TO plens_user_ro;

-- rw role
GRANT USAGE ON SCHEMA plens TO plens_role_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA plens TO plens_role_rw;
GRANT INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA plens TO plens_role_rw;
GRANT plens_role_rw TO plens_user_rw;
-- admin role
GRANT SELECT ON ALL TABLES IN SCHEMA plens TO plens_role_admin;
GRANT USAGE ON SCHEMA plens TO plens_role_admin;
GRANT INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA plens TO plens_role_admin;
GRANT plens_role_admin TO plens_user_admin;


ALTER DEFAULT PRIVILEGES IN SCHEMA plens
  GRANT SELECT ON TABLES TO plens_role_ro, plens_role_rw, plens_role_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA plens
  GRANT INSERT, UPDATE, DELETE ON TABLES TO plens_role_rw, plens_role_admin;

/*
-- Query to list all roles and their members
  SELECT
      r.rolname AS role_name,
      m.rolname AS member_name
  FROM pg_auth_members am
  JOIN pg_roles r ON r.oid = am.roleid
  JOIN pg_roles m ON m.oid = am.member
  ORDER BY role_name, member_name;

-- Current user, session user, and current database:w
  SELECT
      current_user,
      session_user
      from current_database();
*/