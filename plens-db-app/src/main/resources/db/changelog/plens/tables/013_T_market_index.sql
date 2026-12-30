SET search_path TO plens;

CREATE TABLE market_index (
  market_index_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code          text NOT NULL UNIQUE,                 -- NIFTY50, NIFTY500, SENSEX, plus category/sector indexes
  name          text NOT NULL,
  kind          text NOT NULL CHECK (kind IN ('BROAD','SECTOR','CATEGORY')),
  is_benchmark  boolean NOT NULL DEFAULT false,       -- shown in the Analytics selector (FR-5.1)
  provider_ref  text,
  active        boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now()
);

INSERT INTO market_index (code, name, kind, is_benchmark) VALUES
  ('NIFTY50',  'Nifty 50',  'BROAD', true),
  ('NIFTY500', 'Nifty 500', 'BROAD', true),
  ('SENSEX',   'S&P BSE Sensex', 'BROAD', true);
