-- fn_tentukan_level_utang (TSD 5.2 / FSD-2.10)
-- Level nominal : < 500rb Rendah | 500rb-2jt Sedang | > 2jt Tinggi
-- Level waktu   : telat 0 Rendah | 1-14 hari Sedang | >= 15 hari Tinggi
-- Diambil yang tertinggi (AF-1). Kritis bila (> 2jt DAN telat > 30 hari)
-- ATAU (frekuensi 'Sangat Sering' DAN telat > 30 hari). Data kosong -> 'Sedang' (EF-1).
CREATE OR REPLACE FUNCTION fn_tentukan_level_utang(
    p_remaining NUMERIC,
    p_days_late INT,
    p_freq VARCHAR
)
RETURNS VARCHAR
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    v_rank_nominal INT;
    v_rank_waktu   INT;
    v_rank         INT;
BEGIN
    IF p_remaining IS NULL OR p_days_late IS NULL THEN
        RETURN 'Sedang';
    END IF;

    IF (p_remaining > 2000000 AND p_days_late > 30)
       OR (p_freq = 'Sangat Sering' AND p_days_late > 30) THEN
        RETURN 'Kritis';
    END IF;

    v_rank_nominal := CASE WHEN p_remaining < 500000 THEN 1
                           WHEN p_remaining <= 2000000 THEN 2
                           ELSE 3 END;
    v_rank_waktu := CASE WHEN p_days_late <= 0 THEN 1
                         WHEN p_days_late <= 14 THEN 2
                         ELSE 3 END;
    v_rank := GREATEST(v_rank_nominal, v_rank_waktu);

    RETURN CASE v_rank WHEN 1 THEN 'Rendah' WHEN 2 THEN 'Sedang' ELSE 'Tinggi' END;
END;
$$;
