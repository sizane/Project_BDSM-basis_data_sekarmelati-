-- fn_hitung_total_dibayar (TSD 5.2): total pembayaran satu pesanan, 0 bila belum ada.
CREATE OR REPLACE FUNCTION fn_hitung_total_dibayar(p_pesanan_id UUID)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(SUM(b.jumlah), 0)
    FROM pembayaran b
    WHERE b.pesanan_id = p_pesanan_id;
$$;
