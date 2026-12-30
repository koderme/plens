SET search_path TO plens;

CREATE TABLE insight_holding (
  insight_id  uuid NOT NULL REFERENCES insight(insight_id) ON DELETE CASCADE,
  holding_id  uuid NOT NULL REFERENCES holding(holding_id) ON DELETE CASCADE,
  PRIMARY KEY (insight_id, holding_id)
);
