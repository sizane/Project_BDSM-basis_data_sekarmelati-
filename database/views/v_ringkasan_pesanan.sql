-- v_ringkasan_pesanan (TSD 5.3): ringkasan pesanan = total, terbayar, sisa, keterlambatan.
-- days_late: hari lewat tenggat untuk pesanan yang MASIH Belum Lunas (tanggal WIB, Asia/Jakarta).
-- Di PostgreSQL date - date menghasilkan selisih hari (integer), pengganti DATEDIFF(DAY, ...).
CREATE OR REPLACE VIEW v_ringkasan_pesanan
AS
SELECT
    p.pesanan_id,
    p.no_pesanan,
    p.customer_id,
    c.nama_customer,
    p.tanggal_masuk,
    p.tenggat,
    p.tanggal_lunas,
    p.harga_total,
    COALESCE(t.total_paid, 0) AS total_paid,
    p.harga_total - COALESCE(t.total_paid, 0) AS remaining_debt,
    COALESCE(t.payment_count, 0) AS payment_count,
    COALESCE(t.late_count, 0) AS late_count,
    CASE WHEN p.status_pesanan = 'Belum Lunas' AND h.hari_ini > p.tenggat
         THEN (h.hari_ini - p.tenggat) ELSE 0 END AS days_late,
    p.status_pesanan
FROM pesanan p
JOIN customers c ON c.customer_id = p.customer_id
LEFT JOIN v_total_pembayaran t ON t.pesanan_id = p.pesanan_id
CROSS JOIN LATERAL (SELECT (timezone('Asia/Jakarta', now()))::date AS hari_ini) h;
