-- psql -f test.sql < file.csv

\set QUIET 1
\set ON_ERROR_STOP
\t on
\a

\if :{?input}
\else
  \set input -
\endif

-- load values in temporary table
CREATE TEMPORARY TABLE json_model_test(
  jid SERIAL PRIMARY KEY,
  expect BOOLEAN DEFAULT NULL,
  name TEXT NOT NULL,
  jval JSONB NOT NULL,
  checked BOOLEAN DEFAULT NULL
);

\copy json_model_test(expect, name, jval) FROM PSTDIN WITH (FORMAT csv, NULL '\\n')

-- check, exception (eg overflows) lead to FALSE
CREATE OR REPLACE FUNCTION safe_check_model(jval JSONB, name TEXT, error jm_report_entry[])
  RETURNS BOOLEAN IMMUTABLE CALLED ON NULL INPUT AS $$
DECLARE
  message TEXT;
BEGIN
  RETURN check_model(jval, name, error);
EXCEPTION
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS message := MESSAGE_TEXT;
    RAISE NOTICE 'ERROR in check_model: %', message;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- actual tests
UPDATE json_model_test
SET
  jid = jid - 1,                                -- array index is shifted
  checked = safe_check_model(jval, name, NULL)  -- check result
;

-- relational output
SELECT
  :'input' || '[' || jid || ']: ' ||
    CASE
       WHEN expect IS NOT NULL AND expect = checked AND checked THEN 'PASS'
       WHEN expect IS NOT NULL AND expect = checked AND NOT checked THEN 'FAIL'
       WHEN expect IS NOT NULL AND expect <> checked AND checked THEN 'ERROR unexpected PASS'
       WHEN expect IS NOT NULL AND expect <> checked AND NOT checked THEN 'ERROR unexpected FAIL'
       WHEN expect IS NULL AND checked THEN 'PASS'
       WHEN expect IS NULL AND NOT checked THEN 'FAIL'
       ELSE 'ERROR'
    END
FROM json_model_test
ORDER BY jid;
