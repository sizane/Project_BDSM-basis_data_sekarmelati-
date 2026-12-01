-- fn_hitung_frekuensi_utang (TSD 5.2 / FSD-2.9)
-- Rasio >= 70 ATAU keterlambatan >= 3 kali -> 'Sangat Sering'; 40-69 -> 'Sering'; < 40 -> 'Jarang'.
CREATE OR REPLACE FUNCTION fn_hitung_frekuensi_utang(p_ratio NUMERIC, p_late_count INT)
RETURNS VARCHAR
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
        WHEN COALESCE(p_ratio, 0) >= 70 OR COALESCE(p_late_count, 0) >= 3 THEN 'Sangat Sering'
        WHEN COALESCE(p_ratio, 0) >= 40 THEN 'Sering'
        ELSE 'Jarang' 
    END::varchar;
$$;
