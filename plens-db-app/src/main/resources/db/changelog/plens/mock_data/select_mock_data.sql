/*
  1. type psql
  2. enter db, user, password...
  3. \c plens plens_user_rw
  4. \i D:/temp/select_mock_data.sql
*/

SET search_path TO plens;

select * from plens.app_user;
