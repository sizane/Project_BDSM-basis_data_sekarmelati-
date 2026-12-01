-- fn_hitung_sisa_piutang (TSD 5.2): harga_total - total dibayar.
-- Bernilai 0 bila pesanan lunas atau tidak ditemukan.
CREATE OR REPLACE FUNCTION fn_hitung_sisa_piutang(p_pesanan_id UUID)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT GREATEST(
        COALESCE(
            (SELECT ps.harga_total - fn_hitung_total_dibayar(ps.pesanan_id)
               FROM pesanan ps
              WHERE ps.pesanan_id = p_pesanan_id),
            0),
        0);
$$;
