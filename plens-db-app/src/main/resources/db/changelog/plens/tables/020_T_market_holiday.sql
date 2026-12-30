SET search_path TO plens;

CREATE TABLE market_holiday (
  holiday_date  date PRIMARY KEY,
  exchange      text NOT NULL DEFAULT 'NSE',
  description   text
);
