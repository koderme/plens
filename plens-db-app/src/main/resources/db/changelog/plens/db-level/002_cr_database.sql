/*
-- execute file in psql
  1. type psql
  2. enter db, user=postgres
  3. \i D:/temp/002_cr_database.sql
*/

-- Create database
-- User and roles must be created before this.
CREATE DATABASE plens
    WITH
    OWNER = plens_user_admin
    ENCODING = 'UTF8'
    LC_COLLATE = 'en_US.UTF-8'
    LC_CTYPE = 'en_US.UTF-8'
    TEMPLATE = template0
    CONNECTION LIMIT = -1;

GRANT ALL PRIVILEGES ON DATABASE plens TO plens_user_admin;

/*
drop database plens;
*/
