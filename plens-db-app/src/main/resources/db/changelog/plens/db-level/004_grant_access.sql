/*
-- execute file in psql
  1. type psql
  2. \c plens postgres 
  3. \i D:/temp/004_grant_access.sql
*/


SET search_path TO plens;

GRANT plens_role_ro TO plens_user_admin WITH ADMIN OPTION;
GRANT plens_role_rw TO plens_user_admin WITH ADMIN OPTION;
GRANT plens_role_admin TO plens_user_admin WITH ADMIN OPTION;

