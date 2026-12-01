-- fn_riwayat_pembayaran (TSD 5.2): riwayat pembayaran satu pesanan (table-valued).
-- Urutkan di sisi pemanggil: SELECT * FROM fn_riwayat_pembayaran('<uuid>') ORDER BY tanggal_bayar DESC;
CREATE OR REPLACE FUNCTION fn_riwayat_pembayaran(p_pesanan_id UUID)
RETURNS TABLE (tanggal_bayar DATE, jenis_pembayaran VARCHAR, jumlah NUMERIC)
LANGUAGE sql
STABLE
AS $$
    SELECT b.tanggal_bayar, b.jenis_pembayaran, b.jumlah
    FROM pembayaran b
    WHERE b.pesanan_id = p_pesanan_id;
$$;
