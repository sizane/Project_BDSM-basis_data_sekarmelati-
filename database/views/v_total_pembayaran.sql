-- v_total_pembayaran (TSD 5.3): agregasi pembayaran per pesanan.
-- late_count = jumlah pembayaran yang dilakukan SETELAH tenggat pesanan (FSD-2.9 langkah 3).
CREATE OR REPLACE VIEW v_total_pembayaran
AS
SELECT
    p.pesanan_id,
    SUM(b.jumlah) AS total_paid,
    COUNT(*)::int AS payment_count,
    SUM(CASE WHEN b.tanggal_bayar > p.tenggat THEN 1 ELSE 0 END)::int AS late_count
FROM pembayaran b
JOIN pesanan p ON p.pesanan_id = b.pesanan_id
GROUP BY p.pesanan_id;
