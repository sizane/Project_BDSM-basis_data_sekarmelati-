-- trg_update_status_pesanan (TSD 5.4): status Lunas ditentukan di database.
-- Bila akumulasi pembayaran >= harga_total dan status masih Belum Lunas ->
-- status_pesanan = 'Lunas', tanggal_lunas = tanggal bayar terakhir.
-- SQL Server memakai trigger per-statement (tabel inserted); PostgreSQL di sini per-baris (NEW).
CREATE OR REPLACE FUNCTION fn_trg_update_status_pesanan()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE pesanan ps
       SET status_pesanan = 'Lunas',
           tanggal_lunas = x.tanggal_terakhir
      FROM (SELECT b.pesanan_id,
                   SUM(b.jumlah) AS total_bayar,
                   MAX(b.tanggal_bayar) AS tanggal_terakhir
              FROM pembayaran b
             WHERE b.pesanan_id = NEW.pesanan_id
             GROUP BY b.pesanan_id) x
     WHERE x.pesanan_id = ps.pesanan_id
       AND ps.status_pesanan = 'Belum Lunas'
       AND x.total_bayar >= ps.harga_total;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_update_status_pesanan ON pembayaran;
CREATE TRIGGER trg_update_status_pesanan
    AFTER INSERT ON pembayaran
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_update_status_pesanan();
