-- Seed referensi level_utang (TSD 4.3g). Ambang di sini hanya dokumentasi/referensi tampilan;
-- logika klasifikasi sebenarnya ada di fn_tentukan_level_utang (nominal DAN keterlambatan).
-- Kritis tidak punya batas atas (batas_max_piutang NULL).
-- MERGE SQL Server -> INSERT ... ON CONFLICT DO UPDATE.
INSERT INTO level_utang (nama_level, batas_min_piutang, batas_max_piutang) VALUES
    ('Rendah', 0,       500000),
    ('Sedang', 500000,  2000000),
    ('Tinggi', 2000000, NULL),
    ('Kritis', 2000000, NULL)
ON CONFLICT (nama_level) DO UPDATE
    SET batas_min_piutang = EXCLUDED.batas_min_piutang,
        batas_max_piutang = EXCLUDED.batas_max_piutang;
