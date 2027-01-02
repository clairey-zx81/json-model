-- JSON_MODEL_VERSION is 2
CREATE EXTENSION IF NOT EXISTS json_model;

CREATE OR REPLACE FUNCTION json_model_1(val JSONB, path TEXT[], rep jm_report_entry[])
RETURNS BOOLEAN CALLED ON NULL INPUT IMMUTABLE PARALLEL SAFE AS $$
DECLARE
  res BOOL;
  compats_0 INT;
  shared_must_0 INT;
  must_0_0 INT;
  must_1_0 INT;
  must_2_0 INT;
  must_3_0 INT;
  must_4_0 INT;
  must_5_0 INT;
  prop_0 TEXT;
  pval_0 JSONB;
BEGIN
  IF JSONB_TYPEOF(val) = 'object' THEN
    res := TRUE;
    compats_0 := 0x3f;
    shared_must_0 := 0;
    must_0_0 := 0;
    must_1_0 := 0;
    must_2_0 := 0;
    must_3_0 := 0;
    must_4_0 := 0;
    must_5_0 := 0;
    FOR prop_0, pval_0 IN SELECT * FROM JSONB_EACH(val) LOOP
      IF prop_0 = 'a' THEN
        res := JSONB_TYPEOF(pval_0) = 'number' AND (pval_0)::NUMERIC(24) = (pval_0)::FLOAT8 AND (pval_0)::INT8 >= 1;
        shared_must_0 := shared_must_0 + 1;
      ELSEIF prop_0 = 'b' THEN
        res := JSONB_TYPEOF(pval_0) = 'number' AND (pval_0)::NUMERIC(24) = (pval_0)::FLOAT8 AND (pval_0)::INT8 >= 0;
        compats_0 := compats_0 & 0x7;
        must_0_0 := must_0_0 + 1;
        must_1_0 := must_1_0 + 1;
        must_2_0 := must_2_0 + 1;
      ELSEIF prop_0 = 'c' THEN
        res := JSONB_TYPEOF(pval_0) = 'number' AND (pval_0)::NUMERIC(24) = (pval_0)::FLOAT8 AND (pval_0)::INT8 >= 0;
        compats_0 := compats_0 & 0x38;
        must_3_0 := must_3_0 + 1;
        must_4_0 := must_4_0 + 1;
        must_5_0 := must_5_0 + 1;
      ELSEIF prop_0 = 'd' THEN
        res := JSONB_TYPEOF(pval_0) = 'boolean';
        compats_0 := compats_0 & 0x9;
        must_0_0 := must_0_0 + 1;
        must_3_0 := must_3_0 + 1;
      ELSEIF prop_0 = 'e' THEN
        res := JSONB_TYPEOF(pval_0) = 'boolean';
        compats_0 := compats_0 & 0x12;
        must_1_0 := must_1_0 + 1;
        must_4_0 := must_4_0 + 1;
      ELSEIF prop_0 = 'f' THEN
        res := JSONB_TYPEOF(pval_0) = 'boolean';
        compats_0 := compats_0 & 0x24;
        must_2_0 := must_2_0 + 1;
        must_5_0 := must_5_0 + 1;
      ELSE
        res := FALSE;
      END IF;
      IF compats_0 = 0x0 THEN
        res := FALSE;
      END IF;
      IF NOT res THEN
        EXIT;
      END IF;
    END LOOP;
    IF res THEN
      res := shared_must_0 = 1 AND ((compats_0 & 0x1) <> 0 AND must_0_0 = 2 OR (compats_0 & 0x2) <> 0 AND must_1_0 = 2 OR (compats_0 & 0x4) <> 0 AND must_2_0 = 2 OR (compats_0 & 0x8) <> 0 AND must_3_0 = 2 OR (compats_0 & 0x10) <> 0 AND must_4_0 = 2 OR (compats_0 & 0x20) <> 0 AND must_5_0 = 2);
    END IF;
  ELSE
    res := FALSE;
  END IF;
  RETURN res;
END;
$$ LANGUAGE PLpgSQL;

CREATE OR REPLACE FUNCTION check_model_map(name TEXT)
RETURNS TEXT STRICT IMMUTABLE PARALLEL SAFE AS $$
DECLARE
  map JSONB := JSONB '{"":"json_model_1"}';
BEGIN
  RETURN map->>name;
END;
$$ LANGUAGE plpgsql;

--
-- constant maps initialization
--
TRUNCATE jm_constant_maps;

--
-- JSON Model checking entry point
--
-- TODO INOUT rep?
CREATE OR REPLACE FUNCTION check_model(val JSONB, name TEXT, rep jm_report_entry[])
RETURNS BOOLEAN CALLED ON NULL INPUT IMMUTABLE PARALLEL SAFE AS $$
DECLARE
  fun TEXT;
BEGIN
  fun := check_model_map(name);
  IF fun IS NULL THEN
    RAISE EXCEPTION 'model for % not found', name;
  END IF;
  RETURN jm_call(fun, val, NULL, rep);
END;
$$ LANGUAGE plpgsql;
