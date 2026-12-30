SET search_path TO plens;

CREATE TABLE instrument_theme (
  instrument_id  uuid NOT NULL REFERENCES instrument(instrument_id) ON DELETE CASCADE,
  theme_id       uuid NOT NULL REFERENCES theme(theme_id) ON DELETE CASCADE,
  exposure_pct   numeric(5,2) NOT NULL DEFAULT 100 CHECK (exposure_pct > 0 AND exposure_pct <= 100),
  PRIMARY KEY (instrument_id, theme_id)
);
