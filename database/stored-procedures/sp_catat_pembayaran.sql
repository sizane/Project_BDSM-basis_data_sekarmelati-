-- sp_catat_pembayaran (TSD 5.1 / FSD-2.3)
-- Kontrak dengan backend (pesanan.service.ts -> catatPembayaran): hasil lewat parameter OUT.
-- result: SUCCESS | ORDER_NOT_FOUND | AMOUNT_INVALID | OVERPAYMENT | SYSTEM_ERROR
-- Status 'Lunas' diubah oleh trg_update_status_pesanan.
-- Dipanggil:  CALL sp_catat_pembayaran(pesanan_id, admin_id, tanggal, jumlah, jenis, ip, NULL, NULL, NULL, NULL);
CREATE OR REPLACE PROCEDURE sp_catat_pembayaran(
    p_pesanan_id UUID,
    p_admin_id UUID,
    p_tanggal_bayar DATE,
    p_jumlah NUMERIC,
    p_jenis_pembayaran VARCHAR,
    p_ip_address VARCHAR,
    OUT result VARCHAR,
    OUT pembayaran_id UUID,
    OUT sisa_piutang_baru NUMERIC,
    OUT status_pesanan VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin_username VARCHAR(50);
    v_harga_total NUMERIC;
    v_sisa NUMERIC;
    v_jenis VARCHAR(20);
    v_new_id UUID;
BEGIN
    result := NULL;
    pembayaran_id := NULL;
    sisa_piutang_baru := NULL;
    status_pesanan := NULL;

    IF p_jumlah IS NULL OR p_jumlah <= 0 THEN
        result := 'AMOUNT_INVALID';
        RETURN;
    END IF;

    -- Konteks sesi untuk trigger audit (trg_audit_pembayaran, trg_audit_pesanan).
    SELECT a.username INTO v_admin_username FROM admins a WHERE a.admin_id = p_admin_id;
    PERFORM fn_set_konteks_sesi(p_admin_id, v_admin_username, p_ip_address);

    BEGIN
        -- Kunci baris pesanan (pengganti WITH (UPDLOCK, HOLDLOCK)): dua pembayaran bersamaan
        -- tidak bisa sama-sama lolos cek sisa; yang kedua menunggu lalu membaca data terbaru.
        SELECT ps.harga_total INTO v_harga_total
          FROM pesanan ps
         WHERE ps.pesanan_id = p_pesanan_id
           FOR UPDATE;

        IF NOT FOUND THEN
            result := 'ORDER_NOT_FOUND';
            RETURN;
        END IF;

        v_sisa := fn_hitung_sisa_piutang(p_pesanan_id);

        -- Pesanan yang sudah Lunas juga masuk ke sini karena sisanya 0.
        IF p_jumlah > v_sisa THEN
            result := 'OVERPAYMENT';
            RETURN;
        END IF;

        -- Jenis pembayaran disesuaikan: sama dengan sisa => Pelunasan;
        -- 'Pelunasan' tetapi kurang dari sisa => Cicilan; selain itu pakai input.
        v_jenis := CASE
            WHEN p_jumlah = v_sisa THEN 'Pelunasan'
            WHEN p_jenis_pembayaran = 'Pelunasan' THEN 'Cicilan'
            WHEN p_jenis_pembayaran IN ('DP', 'Cicilan') THEN p_jenis_pembayaran
            ELSE 'Cicilan'
        END;

        v_new_id := gen_random_uuid();

        INSERT INTO pembayaran (pembayaran_id, pesanan_id, admin_id, tanggal_bayar, jumlah, jenis_pembayaran)
        VALUES (v_new_id, p_pesanan_id, p_admin_id, p_tanggal_bayar, p_jumlah, v_jenis);

        -- Trigger sudah mengubah status bila lunas.
        sisa_piutang_baru := fn_hitung_sisa_piutang(p_pesanan_id);
        SELECT ps.status_pesanan INTO status_pesanan
          FROM pesanan ps
         WHERE ps.pesanan_id = p_pesanan_id;

        pembayaran_id := v_new_id;
        result := 'SUCCESS';
    EXCEPTION
        WHEN OTHERS THEN
            RAISE WARNING 'sp_catat_pembayaran gagal: % (%)', SQLERRM, SQLSTATE;
            pembayaran_id := NULL;
            sisa_piutang_baru := NULL;
            status_pesanan := NULL;
            result := 'SYSTEM_ERROR';
    END;
END;
$$;
