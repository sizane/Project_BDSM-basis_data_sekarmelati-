-- sp_catat_pengeluaran (TSD 5.1 / FSD-2.4)
-- PostgreSQL: procedure tidak bisa mengembalikan result set, jadi hasil lewat parameter OUT
-- (satu baris): result (SUCCESS | AMOUNT_INVALID | NOTES_REQUIRED | SYSTEM_ERROR), pengeluaran_id.
-- Dipanggil:  CALL sp_catat_pengeluaran(admin_id, tanggal, kategori, jumlah, keterangan, ip, NULL, NULL);
-- (argumen untuk parameter OUT ditulis NULL; nilainya tidak dipakai.)
CREATE OR REPLACE PROCEDURE sp_catat_pengeluaran(
    p_admin_id UUID,
    p_tanggal_pengeluaran DATE,
    p_kategori_pengeluaran VARCHAR,
    p_jumlah NUMERIC,
    p_keterangan VARCHAR,
    p_ip_address VARCHAR,
    OUT result VARCHAR,
    OUT pengeluaran_id UUID
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin_username VARCHAR(50);
    v_new_id UUID;
BEGIN
    result := NULL;
    pengeluaran_id := NULL;

    IF p_jumlah IS NULL OR p_jumlah <= 0 THEN
        result := 'AMOUNT_INVALID';
        RETURN;
    END IF;

    IF p_kategori_pengeluaran = 'Lain-lain' AND length(btrim(COALESCE(p_keterangan, ''))) = 0 THEN
        result := 'NOTES_REQUIRED';
        RETURN;
    END IF;

    SELECT a.username INTO v_admin_username FROM admins a WHERE a.admin_id = p_admin_id;
    PERFORM fn_set_konteks_sesi(p_admin_id, v_admin_username, p_ip_address);

    -- Blok BEGIN ... EXCEPTION = SAVEPOINT: bila gagal, INSERT dan trigger audit ikut dibatalkan.
    BEGIN
        v_new_id := gen_random_uuid();

        INSERT INTO pengeluaran (pengeluaran_id, admin_id, tanggal_pengeluaran, kategori_pengeluaran, jumlah, keterangan)
        VALUES (v_new_id, p_admin_id, p_tanggal_pengeluaran, p_kategori_pengeluaran, p_jumlah, NULLIF(btrim(p_keterangan), ''));

        pengeluaran_id := v_new_id;
        result := 'SUCCESS';
    EXCEPTION
        WHEN OTHERS THEN
            RAISE WARNING 'sp_catat_pengeluaran gagal: % (%)', SQLERRM, SQLSTATE;
            pengeluaran_id := NULL;
            result := 'SYSTEM_ERROR';
    END;
END;
$$;
