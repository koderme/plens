/*
-- execute file in psql
  1. type psql
  2. enter db, user, password...
  3. \c plens plens_user_admin
  4. \i D:/temp/003_cr_schema.sql
*/

-- create schema
CREATE SCHEMA IF NOT EXISTS plens;

GRANT ALL PRIVILEGES ON DATABASE plens TO plens_user_admin;

-- 
CREATE EXTENSION IF NOT EXISTS citext WITH SCHEMA plens;
SET search_path TO plens;

/*
drop schema plens;
drop extension citext;
*/
