-- ============================================================================
-- SEKAR MELATI - INSTALL / ALTER SCRIPT (satu file)
-- Target : SQL Server 2016 SP1 atau lebih baru (butuh CREATE OR ALTER)
-- Aman dijalankan BERULANG KALI (idempotent):
--   * Database & tabel & index : dibuat hanya jika belum ada (data tidak hilang)
--   * Function/View/SP/Trigger : CREATE OR ALTER (otomatis diperbarui)
--   * Seed                     : MERGE / IF NOT EXISTS (tidak menggandakan data)
-- Cara pakai:
--   sqlcmd -S <server> -U <user> -P <pass> -i sekar_melati_install.sql
--   atau buka di SSMS / Azure Data Studio lalu Execute.
-- Catatan: perubahan struktur tabel yang SUDAH ada (tambah kolom, dst.) tidak
--          ditangani otomatis; tulis ALTER TABLE di bagian "MIGRASI" paling bawah.
-- ============================================================================

IF DB_ID(N'sekar_melati_db') IS NULL
    CREATE DATABASE sekar_melati_db;
GO
USE sekar_melati_db;
GO


-- ======================================================================
-- 1. TABEL & INDEX
-- ======================================================================

-- 1. Tabel admins (TSD 4.3a & TSD 5.1 sp_catat_percobaan_login)
IF OBJECT_ID(N'dbo.admins', N'U') IS NULL
BEGIN
    CREATE TABLE admins (
        admin_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_admins PRIMARY KEY DEFAULT NEWID(),
        username VARCHAR(50) NOT NULL CONSTRAINT UQ_admins_username UNIQUE,
        password_hash VARCHAR(255) NOT NULL,
        full_name VARCHAR(100) NOT NULL,
        role VARCHAR(20) NOT NULL CONSTRAINT CK_admins_role CHECK (role IN ('Pemilik', 'Admin', 'Kasir')),
        is_active BIT NOT NULL CONSTRAINT DF_admins_is_active DEFAULT 1,
        failed_login_count INT NOT NULL CONSTRAINT DF_admins_failed_count DEFAULT 0,
        locked_until DATETIME2 NULL,
        last_login_at DATETIME2 NULL,
        active_jti VARCHAR(64) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_admins_created_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- 2. Tabel revoked_tokens (TSD 3.3b & TSD 6.2)
IF OBJECT_ID(N'dbo.revoked_tokens', N'U') IS NULL
BEGIN
    CREATE TABLE revoked_tokens (
        jti VARCHAR(100) NOT NULL CONSTRAINT PK_revoked_tokens PRIMARY KEY,
        admin_id UNIQUEIDENTIFIER NULL CONSTRAINT FK_revoked_tokens_admin FOREIGN KEY REFERENCES admins(admin_id) ON DELETE SET NULL,
        expires_at DATETIME2 NOT NULL,
        revoked_at DATETIME2 NOT NULL CONSTRAINT DF_revoked_tokens_revoked_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- 3. Tabel customers (TSD 4.3b)
IF OBJECT_ID(N'dbo.customers', N'U') IS NULL
BEGIN
    CREATE TABLE customers (
        customer_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_customers PRIMARY KEY DEFAULT NEWID(),
        nama_customer VARCHAR(100) NOT NULL,
        no_kontak VARCHAR(20) NOT NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_customers_created_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- 4. Tabel pesanan (TSD 4.3c & TSD 5.4 trg_update_status_pesanan)
IF OBJECT_ID(N'dbo.pesanan', N'U') IS NULL
BEGIN
    CREATE TABLE pesanan (
        pesanan_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_pesanan PRIMARY KEY DEFAULT NEWID(),
        no_pesanan VARCHAR(20) NOT NULL CONSTRAINT UQ_pesanan_no_pesanan UNIQUE,
        customer_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_pesanan_customer FOREIGN KEY REFERENCES customers(customer_id),
        admin_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_pesanan_admin FOREIGN KEY REFERENCES admins(admin_id),
        tanggal_masuk DATE NOT NULL CONSTRAINT DF_pesanan_tanggal_masuk DEFAULT CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE),
        tenggat DATE NOT NULL,
        harga_total DECIMAL(12, 2) NOT NULL CONSTRAINT CK_pesanan_harga_total CHECK (harga_total > 0),
        status_pesanan VARCHAR(20) NOT NULL CONSTRAINT DF_pesanan_status DEFAULT 'Belum Lunas'
            CONSTRAINT CK_pesanan_status CHECK (status_pesanan IN ('Belum Lunas', 'Lunas')),
        tanggal_lunas DATE NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_pesanan_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_pesanan_tenggat CHECK (tenggat >= tanggal_masuk)
    );
END
GO

-- 5. Tabel item_pesanan (TSD 4.3d)
IF OBJECT_ID(N'dbo.item_pesanan', N'U') IS NULL
BEGIN
    CREATE TABLE item_pesanan (
        item_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_item_pesanan PRIMARY KEY DEFAULT NEWID(),
        pesanan_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_item_pesanan_pesanan FOREIGN KEY REFERENCES pesanan(pesanan_id) ON DELETE CASCADE,
        rincian_pesanan VARCHAR(200) NOT NULL,
        jumlah INT NOT NULL CONSTRAINT CK_item_pesanan_jumlah CHECK (jumlah > 0),
        harga_per_item DECIMAL(12, 2) NOT NULL CONSTRAINT CK_item_pesanan_harga CHECK (harga_per_item > 0)
    );
END
GO

-- 6. Tabel pembayaran (TSD 4.3e)
IF OBJECT_ID(N'dbo.pembayaran', N'U') IS NULL
BEGIN
    CREATE TABLE pembayaran (
        pembayaran_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_pembayaran PRIMARY KEY DEFAULT NEWID(),
        pesanan_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_pembayaran_pesanan FOREIGN KEY REFERENCES pesanan(pesanan_id),
        admin_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_pembayaran_admin FOREIGN KEY REFERENCES admins(admin_id),
        tanggal_bayar DATE NOT NULL CONSTRAINT DF_pembayaran_tanggal_bayar DEFAULT CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE),
        jumlah DECIMAL(12, 2) NOT NULL CONSTRAINT CK_pembayaran_jumlah CHECK (jumlah > 0),
        jenis_pembayaran VARCHAR(20) NOT NULL CONSTRAINT CK_pembayaran_jenis CHECK (jenis_pembayaran IN ('DP', 'Cicilan', 'Pelunasan')),
        created_at DATETIME2 NOT NULL CONSTRAINT DF_pembayaran_created_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- 7. Tabel pengeluaran (TSD 4.3f)
IF OBJECT_ID(N'dbo.pengeluaran', N'U') IS NULL
BEGIN
    CREATE TABLE pengeluaran (
        pengeluaran_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_pengeluaran PRIMARY KEY DEFAULT NEWID(),
        admin_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT FK_pengeluaran_admin FOREIGN KEY REFERENCES admins(admin_id),
        tanggal_pengeluaran DATE NOT NULL,
        kategori_pengeluaran VARCHAR(20) NOT NULL
            CONSTRAINT CK_pengeluaran_kategori CHECK (kategori_pengeluaran IN ('Bahan Baku', 'Upah Jahit', 'Listrik', 'Lain-lain')),
        jumlah DECIMAL(12, 2) NOT NULL CONSTRAINT CK_pengeluaran_jumlah CHECK (jumlah > 0),
        keterangan VARCHAR(255) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_pengeluaran_created_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- 8. Tabel level_utang (TSD 4.3g)
IF OBJECT_ID(N'dbo.level_utang', N'U') IS NULL
BEGIN
    CREATE TABLE level_utang (
        level_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_level_utang PRIMARY KEY DEFAULT NEWID(),
        nama_level VARCHAR(20) NOT NULL CONSTRAINT UQ_level_utang_nama UNIQUE
            CONSTRAINT CK_level_utang_nama CHECK (nama_level IN ('Rendah', 'Sedang', 'Tinggi', 'Kritis')),
        batas_min_piutang DECIMAL(12, 2) NOT NULL,
        batas_max_piutang DECIMAL(12, 2) NULL
    );
END
GO

-- 9. Tabel audit_logs (TSD 6.3 - Append-Only)
IF OBJECT_ID(N'dbo.audit_logs', N'U') IS NULL
BEGIN
    CREATE TABLE audit_logs (
        log_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_audit_logs PRIMARY KEY DEFAULT NEWID(),
        admin_id UNIQUEIDENTIFIER NULL CONSTRAINT FK_audit_logs_admin FOREIGN KEY REFERENCES admins(admin_id) ON DELETE SET NULL,
        admin_username VARCHAR(50) NOT NULL,
        action_type VARCHAR(50) NOT NULL,
        resource_type VARCHAR(50) NULL,
        resource_id UNIQUEIDENTIFIER NULL,
        old_values NVARCHAR(MAX) NULL CONSTRAINT CK_audit_logs_old_json CHECK (old_values IS NULL OR ISJSON(old_values) = 1),
        new_values NVARCHAR(MAX) NULL CONSTRAINT CK_audit_logs_new_json CHECK (new_values IS NULL OR ISJSON(new_values) = 1),
        ip_address VARCHAR(45) NOT NULL,
        user_agent VARCHAR(500) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_audit_logs_created_at DEFAULT SYSUTCDATETIME()
    );
END
GO


-- ======================================================================
-- Index (TSD 4.3)
-- ======================================================================

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_pesanan_customer_id' AND object_id = OBJECT_ID(N'dbo.pesanan'))
    CREATE INDEX IX_pesanan_customer_id ON dbo.pesanan(customer_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_pesanan_status_pesanan' AND object_id = OBJECT_ID(N'dbo.pesanan'))
    CREATE INDEX IX_pesanan_status_pesanan ON dbo.pesanan(status_pesanan);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_pembayaran_pesanan_id' AND object_id = OBJECT_ID(N'dbo.pembayaran'))
    CREATE INDEX IX_pembayaran_pesanan_id ON dbo.pembayaran(pesanan_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_audit_logs_admin_id' AND object_id = OBJECT_ID(N'dbo.audit_logs'))
    CREATE INDEX IX_audit_logs_admin_id ON dbo.audit_logs(admin_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_audit_logs_created_at' AND object_id = OBJECT_ID(N'dbo.audit_logs'))
    CREATE INDEX IX_audit_logs_created_at ON dbo.audit_logs(created_at DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_revoked_tokens_expires_at' AND object_id = OBJECT_ID(N'dbo.revoked_tokens'))
    CREATE INDEX IX_revoked_tokens_expires_at ON dbo.revoked_tokens(expires_at);
GO


-- ======================================================================
-- 2. FUNCTIONS (urutan sesuai dependensi)
-- ======================================================================

-- >>> functions/fn_hitung_total_dibayar.sql
-- fn_hitung_total_dibayar (TSD 5.2): total pembayaran satu pesanan, 0 bila belum ada.
CREATE OR ALTER FUNCTION dbo.fn_hitung_total_dibayar (@pesanan_id UNIQUEIDENTIFIER)
RETURNS DECIMAL(18, 2)
AS
BEGIN
    RETURN (SELECT ISNULL(SUM(jumlah), 0) FROM dbo.pembayaran WHERE pesanan_id = @pesanan_id);
END;
GO

-- >>> functions/fn_hitung_sisa_piutang.sql
-- fn_hitung_sisa_piutang (TSD 5.2): harga_total - total dibayar.
-- Bernilai 0 bila pesanan lunas atau tidak ditemukan.
CREATE OR ALTER FUNCTION dbo.fn_hitung_sisa_piutang (@pesanan_id UNIQUEIDENTIFIER)
RETURNS DECIMAL(18, 2)
AS
BEGIN
    DECLARE @sisa DECIMAL(18, 2);

    SELECT @sisa = harga_total - dbo.fn_hitung_total_dibayar(pesanan_id)
    FROM dbo.pesanan
    WHERE pesanan_id = @pesanan_id;

    RETURN CASE WHEN @sisa IS NULL OR @sisa < 0 THEN 0 ELSE @sisa END;
END;
GO

-- >>> functions/fn_hitung_frekuensi_utang.sql
-- fn_hitung_frekuensi_utang (TSD 5.2 / FSD-2.9)
-- Rasio >= 70 ATAU keterlambatan >= 3 kali -> 'Sangat Sering'; 40-69 -> 'Sering'; < 40 -> 'Jarang'.
CREATE OR ALTER FUNCTION dbo.fn_hitung_frekuensi_utang (@ratio DECIMAL(5, 2), @late_count INT)
RETURNS VARCHAR(15)
AS
BEGIN
    DECLARE @r DECIMAL(5, 2) = ISNULL(@ratio, 0);
    DECLARE @late INT = ISNULL(@late_count, 0);

    RETURN CASE
        WHEN @r >= 70 OR @late >= 3 THEN 'Sangat Sering'
        WHEN @r >= 40 THEN 'Sering'
        ELSE 'Jarang'
    END;
END;
GO

-- >>> functions/fn_tentukan_level_utang.sql
-- fn_tentukan_level_utang (TSD 5.2 / FSD-2.10)
-- Level nominal : < 500rb Rendah | 500rb-2jt Sedang | > 2jt Tinggi
-- Level waktu   : telat 0 Rendah | 1-14 hari Sedang | >= 15 hari Tinggi
-- Diambil yang tertinggi (AF-1). Kritis bila (> 2jt DAN telat > 30 hari)
-- ATAU (frekuensi 'Sangat Sering' DAN telat > 30 hari). Data kosong -> 'Sedang' (EF-1).
CREATE OR ALTER FUNCTION dbo.fn_tentukan_level_utang (
    @remaining DECIMAL(12, 2),
    @days_late INT,
    @freq VARCHAR(15)
)
RETURNS VARCHAR(10)
AS
BEGIN
    IF @remaining IS NULL OR @days_late IS NULL
        RETURN 'Sedang';

    IF (@remaining > 2000000 AND @days_late > 30)
       OR (@freq = 'Sangat Sering' AND @days_late > 30)
        RETURN 'Kritis';

    DECLARE @rank_nominal INT = CASE WHEN @remaining < 500000 THEN 1
                                     WHEN @remaining <= 2000000 THEN 2
                                     ELSE 3 END;
    DECLARE @rank_waktu INT = CASE WHEN @days_late <= 0 THEN 1
                                   WHEN @days_late <= 14 THEN 2
                                   ELSE 3 END;
    DECLARE @rank INT = CASE WHEN @rank_nominal >= @rank_waktu THEN @rank_nominal ELSE @rank_waktu END;

    RETURN CASE @rank WHEN 1 THEN 'Rendah' WHEN 2 THEN 'Sedang' ELSE 'Tinggi' END;
END;
GO

-- >>> functions/fn_riwayat_pembayaran.sql
-- fn_riwayat_pembayaran (TSD 5.2): riwayat pembayaran satu pesanan (inline table-valued).
-- Urutkan di sisi pemanggil: SELECT * FROM dbo.fn_riwayat_pembayaran(@id) ORDER BY tanggal_bayar DESC;
CREATE OR ALTER FUNCTION dbo.fn_riwayat_pembayaran (@pesanan_id UNIQUEIDENTIFIER)
RETURNS TABLE
AS
RETURN (
    SELECT tanggal_bayar, jenis_pembayaran, jumlah
    FROM dbo.pembayaran
    WHERE pesanan_id = @pesanan_id
);
GO


-- ======================================================================
-- 3. VIEWS (urutan sesuai dependensi)
-- ======================================================================

-- >>> views/v_total_pembayaran.sql
-- v_total_pembayaran (TSD 5.3): agregasi pembayaran per pesanan.
-- late_count = jumlah pembayaran yang dilakukan SETELAH tenggat pesanan (FSD-2.9 langkah 3).
CREATE OR ALTER VIEW dbo.v_total_pembayaran
AS
SELECT
    p.pesanan_id,
    SUM(b.jumlah) AS total_paid,
    COUNT(*) AS payment_count,
    SUM(CASE WHEN b.tanggal_bayar > p.tenggat THEN 1 ELSE 0 END) AS late_count
FROM dbo.pembayaran b
JOIN dbo.pesanan p ON p.pesanan_id = b.pesanan_id
GROUP BY p.pesanan_id;
GO

-- >>> views/v_ringkasan_pesanan.sql
-- v_ringkasan_pesanan (TSD 5.3): ringkasan pesanan = total, terbayar, sisa, keterlambatan.
-- days_late: hari lewat tenggat untuk pesanan yang MASIH Belum Lunas (tanggal WIB = UTC+7).
CREATE OR ALTER VIEW dbo.v_ringkasan_pesanan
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
    ISNULL(t.total_paid, 0) AS total_paid,
    p.harga_total - ISNULL(t.total_paid, 0) AS remaining_debt,
    ISNULL(t.payment_count, 0) AS payment_count,
    ISNULL(t.late_count, 0) AS late_count,
    CASE WHEN p.status_pesanan = 'Belum Lunas' AND h.hari_ini > p.tenggat
         THEN DATEDIFF(DAY, p.tenggat, h.hari_ini) ELSE 0 END AS days_late,
    p.status_pesanan
FROM dbo.pesanan p
JOIN dbo.customers c ON c.customer_id = p.customer_id
LEFT JOIN dbo.v_total_pembayaran t ON t.pesanan_id = p.pesanan_id
CROSS APPLY (SELECT CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE) AS hari_ini) h;
GO

-- >>> views/v_daftar_piutang.sql
-- v_daftar_piutang (TSD 5.3 / FSD-2.5): pesanan berstatus Belum Lunas.
CREATE OR ALTER VIEW dbo.v_daftar_piutang
AS
SELECT
    customer_id,
    nama_customer,
    pesanan_id,
    no_pesanan,
    harga_total,
    remaining_debt,
    tenggat,
    status_pesanan
FROM dbo.v_ringkasan_pesanan
WHERE status_pesanan = 'Belum Lunas';
GO

-- >>> views/v_riwayat_transaksi.sql
-- v_riwayat_transaksi (TSD 5.3 / FSD-2.6): sumber pencarian riwayat.
-- Filter nama / nomor / tanggal dikerjakan query Express (parameterized).
CREATE OR ALTER VIEW dbo.v_riwayat_transaksi
AS
SELECT
    pesanan_id,
    no_pesanan,
    nama_customer,
    tanggal_masuk,
    harga_total,
    total_paid,
    remaining_debt,
    status_pesanan
FROM dbo.v_ringkasan_pesanan;
GO

-- >>> views/v_frekuensi_utang.sql
-- v_frekuensi_utang (TSD 5.3 / FSD-2.9): statistik berutang per pelanggan.
-- Pesanan dianggap "berutang" bila belum lunas ATAU lunasnya setelah tanggal masuk
-- (artinya tidak dibayar penuh di hari pemesanan).
CREATE OR ALTER VIEW dbo.v_frekuensi_utang
AS
SELECT
    customer_id,
    nama_customer,
    COUNT(*) AS total_pesanan,
    SUM(CASE WHEN status_pesanan = 'Belum Lunas' OR tanggal_lunas > tanggal_masuk THEN 1 ELSE 0 END) AS debt_pesanan,
    SUM(late_count) AS total_late,
    SUM(remaining_debt) AS total_debt,
    MAX(days_late) AS max_days_late
FROM dbo.v_ringkasan_pesanan
GROUP BY customer_id, nama_customer;
GO

-- >>> views/v_laporan_level_utang.sql
-- v_laporan_level_utang (TSD 5.3 / FSD-2.8 - 2.10): level utang per pelanggan yang MASIH berutang.
-- AF-1 FSD-2.9: pelanggan dengan 1 pesanan dikategorikan dari status keterlambatan pesanan itu saja
-- (rasio 100% / 0%), bukan dari rasio, supaya pelanggan baru tidak otomatis 'Sangat Sering'.
CREATE OR ALTER VIEW dbo.v_laporan_level_utang
AS
SELECT
    f.customer_id,
    f.nama_customer,
    f.total_debt,
    fr.freq_category,
    f.total_late,
    f.max_days_late AS days_late,
    lv.debt_level
FROM dbo.v_frekuensi_utang f
CROSS APPLY (
    SELECT dbo.fn_hitung_frekuensi_utang(
        CAST(CASE WHEN f.total_pesanan = 1
                  THEN CASE WHEN f.total_late > 0 OR f.max_days_late > 0 THEN 100 ELSE 0 END
                  ELSE 100.0 * f.debt_pesanan / NULLIF(f.total_pesanan, 0)
             END AS DECIMAL(5, 2)),
        f.total_late
    ) AS freq_category
) fr
CROSS APPLY (
    SELECT dbo.fn_tentukan_level_utang(f.total_debt, f.max_days_late, fr.freq_category) AS debt_level
) lv
WHERE f.total_debt > 0;
GO

-- >>> views/v_audit_detail.sql
-- v_audit_detail (TSD 5.3 menulis "v_AuditDetail"; backend memakai nama v_audit_detail).
CREATE OR ALTER VIEW dbo.v_audit_detail
AS
SELECT
    log_id,
    created_at,
    admin_username,
    action_type,
    resource_type,
    resource_id,
    old_values,
    new_values,
    ip_address,
    user_agent
FROM dbo.audit_logs;
GO


-- ======================================================================
-- 4. STORED PROCEDURES
-- ======================================================================

-- >>> stored-procedures/sp_tulis_audit_log.sql
-- sp_tulis_audit_log (TSD 5.1): kejadian yang tidak dicatat trigger
-- (LOGIN_FAILED tanpa baris admin, LOGOUT, ACCESS_DENIED, ROLE_CHANGED, dst.). Append-only.
CREATE OR ALTER PROCEDURE dbo.sp_tulis_audit_log
    @admin_id UNIQUEIDENTIFIER = NULL,
    @admin_username VARCHAR(50),
    @action_type VARCHAR(50),
    @resource_type VARCHAR(50) = NULL,
    @resource_id UNIQUEIDENTIFIER = NULL,
    @new_values NVARCHAR(MAX) = NULL,
    @ip_address VARCHAR(45),
    @user_agent VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Kolom new_values punya CHECK ISJSON; bungkus teks biasa agar log tidak ditolak.
    IF @new_values IS NOT NULL AND ISJSON(@new_values) = 0
        SET @new_values = (SELECT @new_values AS pesan FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    INSERT INTO dbo.audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address, user_agent)
    VALUES (
        @admin_id,
        ISNULL(@admin_username, 'unknown'),
        @action_type,
        @resource_type,
        @resource_id,
        NULL,
        @new_values,
        ISNULL(@ip_address, 'unknown'),
        @user_agent
    );
END;
GO

-- >>> stored-procedures/sp_catat_percobaan_login.sql
-- SP 2: sp_catat_percobaan_login (TSD 5.1)
CREATE OR ALTER PROCEDURE dbo.sp_catat_percobaan_login
    @username VARCHAR(50),
    @success BIT,
    @ip_address VARCHAR(45),
    @user_agent VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @admin_id UNIQUEIDENTIFIER;
    SELECT @admin_id = admin_id FROM admins WHERE username = @username;
    IF @admin_id IS NULL RETURN;

    EXEC sp_set_session_context @key = N'ip_address', @value = @ip_address;
    EXEC sp_set_session_context @key = N'user_agent', @value = @user_agent;

    IF @success = 1
    BEGIN
        UPDATE admins
        SET failed_login_count = 0,
            locked_until = NULL,
            last_login_at = SYSUTCDATETIME()
        WHERE admin_id = @admin_id;
    END
    ELSE
    BEGIN
        UPDATE admins
        SET failed_login_count = CASE
                WHEN locked_until IS NOT NULL AND locked_until <= SYSUTCDATETIME() THEN 1
                ELSE failed_login_count + 1
            END,
            locked_until = CASE
                WHEN (CASE WHEN locked_until IS NOT NULL AND locked_until <= SYSUTCDATETIME() THEN 1 ELSE failed_login_count + 1 END) >= 3
                    THEN DATEADD(MINUTE, 15, SYSUTCDATETIME())
                ELSE NULL
            END
        WHERE admin_id = @admin_id;
    END
END;
GO

-- >>> stored-procedures/sp_catat_pesanan_baru.sql
-- SP 3: sp_catat_pesanan_baru (TSD 5.1) - mendukung multi-item via JSON
CREATE OR ALTER PROCEDURE dbo.sp_catat_pesanan_baru
    @admin_id UNIQUEIDENTIFIER,
    @nama_customer VARCHAR(100),
    @no_kontak VARCHAR(20),
    @items_json NVARCHAR(MAX),
    @dp DECIMAL(12, 2) = 0,
    @tenggat DATE,
    @ip_address VARCHAR(45),
    @user_agent VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hari_ini DATE = CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE);

    IF @items_json IS NULL OR ISJSON(@items_json) <> 1
    BEGIN
        SELECT 'ITEMS_INVALID' AS result; RETURN;
    END

    DECLARE @items TABLE (
        rincian_pesanan VARCHAR(200),
        kuantitas INT,
        harga_per_item DECIMAL(12, 2)
    );

    INSERT INTO @items (rincian_pesanan, kuantitas, harga_per_item)
    SELECT
        LEFT(LTRIM(RTRIM(rincian_pesanan)), 200),
        kuantitas,
        harga_per_item
    FROM OPENJSON(@items_json)
    WITH (
        rincian_pesanan VARCHAR(200) '$.rincian_pesanan',
        kuantitas INT '$.kuantitas',
        harga_per_item DECIMAL(12, 2) '$.harga_per_item'
    );

    IF NOT EXISTS (SELECT 1 FROM @items)
       OR EXISTS (SELECT 1 FROM @items WHERE rincian_pesanan IS NULL OR rincian_pesanan = '')
    BEGIN
        SELECT 'ITEMS_INVALID' AS result; RETURN;
    END

    IF EXISTS (SELECT 1 FROM @items WHERE kuantitas IS NULL OR kuantitas <= 0)
    BEGIN
        SELECT 'QTY_INVALID' AS result; RETURN;
    END

    IF EXISTS (SELECT 1 FROM @items WHERE harga_per_item IS NULL OR harga_per_item <= 0)
    BEGIN
        SELECT 'PRICE_INVALID' AS result; RETURN;
    END

    DECLARE @total DECIMAL(12, 2) = (
        SELECT SUM(CAST(kuantitas AS DECIMAL(12, 2)) * harga_per_item) FROM @items
    );

    IF @total IS NULL OR @total <= 0 BEGIN SELECT 'PRICE_INVALID' AS result; RETURN; END
    IF @dp < 0 BEGIN SELECT 'DP_NEGATIVE' AS result; RETURN; END
    IF @dp > @total BEGIN SELECT 'DP_EXCEEDS_TOTAL' AS result; RETURN; END
    IF @tenggat < @hari_ini BEGIN SELECT 'DUE_DATE_INVALID' AS result; RETURN; END

    DECLARE @admin_username VARCHAR(50);
    SELECT @admin_username = username FROM admins WHERE admin_id = @admin_id;

    EXEC sp_set_session_context @key = N'admin_id', @value = @admin_id;
    EXEC sp_set_session_context @key = N'admin_username', @value = @admin_username;
    EXEC sp_set_session_context @key = N'ip_address', @value = @ip_address;
    EXEC sp_set_session_context @key = N'user_agent', @value = @user_agent;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @customer_id UNIQUEIDENTIFIER;
        SELECT @customer_id = customer_id
        FROM customers
        WHERE nama_customer = @nama_customer AND no_kontak = @no_kontak;

        IF @customer_id IS NULL
        BEGIN
            SET @customer_id = NEWID();
            INSERT INTO customers (customer_id, nama_customer, no_kontak)
            VALUES (@customer_id, @nama_customer, @no_kontak);
        END

        -- Generate nomor nota unik SM-yyMMdd-XXX
        DECLARE @prefix VARCHAR(10) = 'SM-' + FORMAT(@hari_ini, 'yyMMdd') + '-';
        DECLARE @last_seq INT = 0;

        SELECT @last_seq = ISNULL(MAX(TRY_CAST(RIGHT(no_pesanan, 3) AS INT)), 0)
        FROM pesanan WITH (UPDLOCK, HOLDLOCK)
        WHERE no_pesanan LIKE @prefix + '%';

        DECLARE @no_pesanan VARCHAR(20) = @prefix + RIGHT('000' + CAST(@last_seq + 1 AS VARCHAR(3)), 3);
        DECLARE @pesanan_id UNIQUEIDENTIFIER = NEWID();

        INSERT INTO pesanan (pesanan_id, no_pesanan, customer_id, admin_id, tanggal_masuk, tenggat, harga_total, status_pesanan)
        VALUES (@pesanan_id, @no_pesanan, @customer_id, @admin_id, @hari_ini, @tenggat, @total, 'Belum Lunas');

        INSERT INTO item_pesanan (pesanan_id, rincian_pesanan, jumlah, harga_per_item)
        SELECT @pesanan_id, rincian_pesanan, kuantitas, harga_per_item
        FROM @items;

        IF @dp > 0
        BEGIN
            INSERT INTO pembayaran (pesanan_id, admin_id, tanggal_bayar, jumlah, jenis_pembayaran)
            VALUES (@pesanan_id, @admin_id, @hari_ini, @dp, CASE WHEN @dp = @total THEN 'Pelunasan' ELSE 'DP' END);
        END

        DECLARE @sisa_piutang DECIMAL(18, 2) = dbo.fn_hitung_sisa_piutang(@pesanan_id);
        DECLARE @status_pesanan VARCHAR(20);
        SELECT @status_pesanan = status_pesanan FROM pesanan WHERE pesanan_id = @pesanan_id;

        COMMIT TRANSACTION;

        SELECT
            'SUCCESS' AS result,
            @pesanan_id AS pesanan_id,
            @no_pesanan AS no_pesanan,
            @total AS harga_total,
            @sisa_piutang AS sisa_piutang,
            @status_pesanan AS status_pesanan;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SELECT 'SYSTEM_ERROR' AS result;
    END CATCH
END;
GO

-- >>> stored-procedures/sp_catat_pembayaran.sql
-- sp_catat_pembayaran (TSD 5.1 / FSD-2.3)
-- Kontrak dengan backend (pesanan.service.ts -> catatPembayaran): hasil lewat OUTPUT parameter.
-- result: SUCCESS | ORDER_NOT_FOUND | AMOUNT_INVALID | OVERPAYMENT | SYSTEM_ERROR
-- Status 'Lunas' diubah oleh trg_update_status_pesanan.
CREATE OR ALTER PROCEDURE dbo.sp_catat_pembayaran
    @pesanan_id UNIQUEIDENTIFIER,
    @admin_id UNIQUEIDENTIFIER,
    @tanggal_bayar DATE,
    @jumlah DECIMAL(12, 2),
    @jenis_pembayaran VARCHAR(20),
    @ip_address VARCHAR(45),
    @result VARCHAR(30) OUTPUT,
    @pembayaran_id UNIQUEIDENTIFIER = NULL OUTPUT,
    @sisa_piutang_baru DECIMAL(12, 2) = NULL OUTPUT,
    @status_pesanan VARCHAR(20) = NULL OUTPUT,
    @user_agent VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @result = NULL;
    SET @pembayaran_id = NULL;
    SET @sisa_piutang_baru = NULL;
    SET @status_pesanan = NULL;

    IF @jumlah IS NULL OR @jumlah <= 0
    BEGIN
        SET @result = 'AMOUNT_INVALID';
        RETURN;
    END

    -- Konteks sesi untuk trigger audit (trg_audit_pembayaran, trg_audit_pesanan).
    DECLARE @admin_username VARCHAR(50);
    SELECT @admin_username = username FROM dbo.admins WHERE admin_id = @admin_id;

    EXEC sys.sp_set_session_context @key = N'admin_id', @value = @admin_id;
    EXEC sys.sp_set_session_context @key = N'admin_username', @value = @admin_username;
    EXEC sys.sp_set_session_context @key = N'ip_address', @value = @ip_address;
    EXEC sys.sp_set_session_context @key = N'user_agent', @value = @user_agent;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Kunci baris pesanan: dua pembayaran bersamaan tidak bisa sama-sama lolos cek sisa.
        DECLARE @harga_total DECIMAL(12, 2);
        SELECT @harga_total = harga_total
        FROM dbo.pesanan WITH (UPDLOCK, HOLDLOCK)
        WHERE pesanan_id = @pesanan_id;

        IF @harga_total IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @result = 'ORDER_NOT_FOUND';
            RETURN;
        END

        DECLARE @sisa DECIMAL(18, 2) = dbo.fn_hitung_sisa_piutang(@pesanan_id);

        -- Pesanan yang sudah Lunas juga masuk ke sini karena sisanya 0.
        IF @jumlah > @sisa
        BEGIN
            ROLLBACK TRANSACTION;
            SET @result = 'OVERPAYMENT';
            RETURN;
        END

        -- Jenis pembayaran disesuaikan: sama dengan sisa => Pelunasan;
        -- 'Pelunasan' tetapi kurang dari sisa => Cicilan; selain itu pakai input.
        DECLARE @jenis VARCHAR(20) = CASE
            WHEN @jumlah = @sisa THEN 'Pelunasan'
            WHEN @jenis_pembayaran = 'Pelunasan' THEN 'Cicilan'
            WHEN @jenis_pembayaran IN ('DP', 'Cicilan') THEN @jenis_pembayaran
            ELSE 'Cicilan'
        END;

        -- ID dibuat di sini (bukan OUTPUT INSERTED) karena tabel pembayaran punya trigger INSERT.
        DECLARE @new_id UNIQUEIDENTIFIER = NEWID();

        INSERT INTO dbo.pembayaran (pembayaran_id, pesanan_id, admin_id, tanggal_bayar, jumlah, jenis_pembayaran)
        VALUES (@new_id, @pesanan_id, @admin_id, @tanggal_bayar, @jumlah, @jenis);

        -- Trigger sudah mengubah status bila lunas.
        SET @sisa_piutang_baru = dbo.fn_hitung_sisa_piutang(@pesanan_id);
        SELECT @status_pesanan = status_pesanan FROM dbo.pesanan WHERE pesanan_id = @pesanan_id;

        COMMIT TRANSACTION;

        SET @pembayaran_id = @new_id;
        SET @result = 'SUCCESS';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @pembayaran_id = NULL;
        SET @sisa_piutang_baru = NULL;
        SET @status_pesanan = NULL;
        SET @result = 'SYSTEM_ERROR';
    END CATCH
END;
GO

-- >>> stored-procedures/sp_catat_pengeluaran.sql
-- sp_catat_pengeluaran (TSD 5.1 / FSD-2.4)
-- Mengembalikan 1 baris: result (SUCCESS | AMOUNT_INVALID | NOTES_REQUIRED | SYSTEM_ERROR), pengeluaran_id.
CREATE OR ALTER PROCEDURE dbo.sp_catat_pengeluaran
    @admin_id UNIQUEIDENTIFIER,
    @tanggal_pengeluaran DATE,
    @kategori_pengeluaran VARCHAR(20),
    @jumlah DECIMAL(12, 2),
    @keterangan VARCHAR(255) = NULL,
    @ip_address VARCHAR(45),
    @user_agent VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @jumlah IS NULL OR @jumlah <= 0
    BEGIN
        SELECT 'AMOUNT_INVALID' AS result, CAST(NULL AS UNIQUEIDENTIFIER) AS pengeluaran_id;
        RETURN;
    END

    IF @kategori_pengeluaran = 'Lain-lain' AND LEN(LTRIM(RTRIM(ISNULL(@keterangan, '')))) = 0
    BEGIN
        SELECT 'NOTES_REQUIRED' AS result, CAST(NULL AS UNIQUEIDENTIFIER) AS pengeluaran_id;
        RETURN;
    END

    DECLARE @admin_username VARCHAR(50);
    SELECT @admin_username = username FROM dbo.admins WHERE admin_id = @admin_id;

    EXEC sys.sp_set_session_context @key = N'admin_id', @value = @admin_id;
    EXEC sys.sp_set_session_context @key = N'admin_username', @value = @admin_username;
    EXEC sys.sp_set_session_context @key = N'ip_address', @value = @ip_address;
    EXEC sys.sp_set_session_context @key = N'user_agent', @value = @user_agent;

    BEGIN TRY
        DECLARE @new_id UNIQUEIDENTIFIER = NEWID();

        INSERT INTO dbo.pengeluaran (pengeluaran_id, admin_id, tanggal_pengeluaran, kategori_pengeluaran, jumlah, keterangan)
        VALUES (@new_id, @admin_id, @tanggal_pengeluaran, @kategori_pengeluaran, @jumlah, NULLIF(LTRIM(RTRIM(@keterangan)), ''));

        SELECT 'SUCCESS' AS result, @new_id AS pengeluaran_id;
    END TRY
    BEGIN CATCH
        SELECT 'SYSTEM_ERROR' AS result, CAST(NULL AS UNIQUEIDENTIFIER) AS pengeluaran_id;
    END CATCH
END;
GO


-- ======================================================================
-- 5. TRIGGERS
-- ======================================================================

-- >>> triggers/trg_update_status_pesanan.sql
-- trg_update_status_pesanan (TSD 5.4): status Lunas ditentukan di database.
-- Bila akumulasi pembayaran >= harga_total dan status masih Belum Lunas ->
-- status_pesanan = 'Lunas', tanggal_lunas = tanggal bayar terakhir.
CREATE OR ALTER TRIGGER dbo.trg_update_status_pesanan
ON dbo.pembayaran
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE ps
    SET status_pesanan = 'Lunas',
        tanggal_lunas = x.tanggal_terakhir
    FROM dbo.pesanan ps
    JOIN (
        SELECT b.pesanan_id,
               SUM(b.jumlah) AS total_bayar,
               MAX(b.tanggal_bayar) AS tanggal_terakhir
        FROM dbo.pembayaran b
        WHERE b.pesanan_id IN (SELECT pesanan_id FROM inserted)
        GROUP BY b.pesanan_id
    ) x ON x.pesanan_id = ps.pesanan_id
    WHERE ps.status_pesanan = 'Belum Lunas'
      AND x.total_bayar >= ps.harga_total;
END;
GO

-- >>> triggers/trg_audit_pesanan.sql
-- trg_audit_pesanan (TSD 5.4): ORDER_CREATED / ORDER_UPDATED ke audit_logs.
-- Identitas pelaku dibaca dari SESSION_CONTEXT yang di-set oleh stored procedure / backend.
CREATE OR ALTER TRIGGER dbo.trg_audit_pesanan
ON dbo.pesanan
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @admin_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N'admin_id') AS UNIQUEIDENTIFIER);
    DECLARE @admin_username VARCHAR(50) = ISNULL(CAST(SESSION_CONTEXT(N'admin_username') AS VARCHAR(50)), 'system');
    DECLARE @ip VARCHAR(45) = ISNULL(CAST(SESSION_CONTEXT(N'ip_address') AS VARCHAR(45)), 'unknown');
    DECLARE @ua VARCHAR(500) = CAST(SESSION_CONTEXT(N'user_agent') AS VARCHAR(500));

    INSERT INTO dbo.audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address, user_agent)
    SELECT
        @admin_id,
        @admin_username,
        CASE WHEN d.pesanan_id IS NULL THEN 'ORDER_CREATED' ELSE 'ORDER_UPDATED' END,
        'pesanan',
        i.pesanan_id,
        CASE WHEN d.pesanan_id IS NULL THEN NULL
             ELSE (SELECT d.no_pesanan AS no_pesanan, d.harga_total AS harga_total, d.status_pesanan AS status_pesanan
                   FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) END,
        (SELECT i.no_pesanan AS no_pesanan, i.harga_total AS harga_total, i.status_pesanan AS status_pesanan
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        @ip,
        @ua
    FROM inserted i
    LEFT JOIN deleted d ON d.pesanan_id = i.pesanan_id;
END;
GO

-- >>> triggers/trg_audit_pembayaran.sql
-- trg_audit_pembayaran (TSD 5.4): PAYMENT_CREATED ke audit_logs.
CREATE OR ALTER TRIGGER dbo.trg_audit_pembayaran
ON dbo.pembayaran
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @admin_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N'admin_id') AS UNIQUEIDENTIFIER);
    DECLARE @admin_username VARCHAR(50) = ISNULL(CAST(SESSION_CONTEXT(N'admin_username') AS VARCHAR(50)), 'system');
    DECLARE @ip VARCHAR(45) = ISNULL(CAST(SESSION_CONTEXT(N'ip_address') AS VARCHAR(45)), 'unknown');
    DECLARE @ua VARCHAR(500) = CAST(SESSION_CONTEXT(N'user_agent') AS VARCHAR(500));

    INSERT INTO dbo.audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address, user_agent)
    SELECT
        @admin_id,
        @admin_username,
        'PAYMENT_CREATED',
        'pembayaran',
        i.pembayaran_id,
        NULL,
        (SELECT i.pesanan_id AS pesanan_id, i.jumlah AS jumlah, i.jenis_pembayaran AS jenis_pembayaran
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        @ip,
        @ua
    FROM inserted i;
END;
GO

-- >>> triggers/trg_audit_pengeluaran.sql
-- trg_audit_pengeluaran (TSD 5.4): EXPENSE_CREATED ke audit_logs.
CREATE OR ALTER TRIGGER dbo.trg_audit_pengeluaran
ON dbo.pengeluaran
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @admin_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N'admin_id') AS UNIQUEIDENTIFIER);
    DECLARE @admin_username VARCHAR(50) = ISNULL(CAST(SESSION_CONTEXT(N'admin_username') AS VARCHAR(50)), 'system');
    DECLARE @ip VARCHAR(45) = ISNULL(CAST(SESSION_CONTEXT(N'ip_address') AS VARCHAR(45)), 'unknown');
    DECLARE @ua VARCHAR(500) = CAST(SESSION_CONTEXT(N'user_agent') AS VARCHAR(500));

    INSERT INTO dbo.audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address, user_agent)
    SELECT
        @admin_id,
        @admin_username,
        'EXPENSE_CREATED',
        'pengeluaran',
        i.pengeluaran_id,
        NULL,
        (SELECT i.kategori_pengeluaran AS kategori_pengeluaran, i.jumlah AS jumlah
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        @ip,
        @ua
    FROM inserted i;
END;
GO

-- >>> triggers/trg_audit_login.sql
-- trg_audit_login (TSD 5.4): login berhasil, gagal, dan lockout dicatat dari perubahan tabel admins
-- yang dilakukan sp_catat_percobaan_login. IP dari SESSION_CONTEXT('ip_address').
-- action_type: LOGIN_SUCCESS | LOGIN_FAILED | LOGIN_LOCKED (selaras dengan filter 'LOGIN%' di backend).
-- Kegagalan menulis log tidak boleh membatalkan login (TRY...CATCH).
CREATE OR ALTER TRIGGER dbo.trg_audit_login
ON dbo.admins
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- Di dalam trigger XACT_ABORT bawaannya ON; dimatikan supaya error pada log bisa ditelan CATCH
    -- tanpa menggagalkan UPDATE login.
    SET XACT_ABORT OFF;

    IF NOT (UPDATE(last_login_at) OR UPDATE(failed_login_count) OR UPDATE(locked_until))
        RETURN;

    BEGIN TRY
        DECLARE @ip VARCHAR(45) = ISNULL(CAST(SESSION_CONTEXT(N'ip_address') AS VARCHAR(45)), 'unknown');
        DECLARE @ua VARCHAR(500) = CAST(SESSION_CONTEXT(N'user_agent') AS VARCHAR(500));
        DECLARE @min_dt DATETIME2 = CAST('0001-01-01' AS DATETIME2);

        INSERT INTO dbo.audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address, user_agent)
        SELECT
            i.admin_id,
            i.username,
            CASE
                WHEN i.last_login_at > ISNULL(d.last_login_at, @min_dt) THEN 'LOGIN_SUCCESS'
                WHEN i.locked_until IS NOT NULL AND (d.locked_until IS NULL OR i.locked_until <> d.locked_until) THEN 'LOGIN_LOCKED'
                ELSE 'LOGIN_FAILED'
            END,
            'Autentikasi',
            i.admin_id,
            NULL,
            (SELECT
                 CASE
                     WHEN i.last_login_at > ISNULL(d.last_login_at, @min_dt) THEN 'Berhasil'
                     WHEN i.locked_until IS NOT NULL AND (d.locked_until IS NULL OR i.locked_until <> d.locked_until) THEN 'Terkunci'
                     ELSE 'Gagal'
                 END AS hasil,
                 i.failed_login_count AS percobaan_gagal
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
            @ip,
            @ua
        FROM inserted i
        JOIN deleted d ON d.admin_id = i.admin_id
        WHERE i.last_login_at > ISNULL(d.last_login_at, @min_dt)
           OR (i.failed_login_count <> d.failed_login_count AND i.failed_login_count > 0)
           OR (i.locked_until IS NOT NULL AND (d.locked_until IS NULL OR i.locked_until <> d.locked_until));
    END TRY
    BEGIN CATCH
        -- Sengaja ditelan: proses login tetap berjalan.
        RETURN;
    END CATCH
END;
GO


-- ======================================================================
-- 6. SEED DATA
-- ======================================================================

-- >>> seeds/01_level_utang.sql
-- Seed referensi level_utang (TSD 4.3g). Ambang di sini hanya dokumentasi/referensi tampilan;
-- logika klasifikasi sebenarnya ada di dbo.fn_tentukan_level_utang (nominal DAN keterlambatan).
-- Kritis tidak punya batas atas (batas_max_piutang NULL).
MERGE dbo.level_utang AS t
USING (VALUES
    ('Rendah', CAST(0 AS DECIMAL(12, 2)),       CAST(500000 AS DECIMAL(12, 2))),
    ('Sedang', CAST(500000 AS DECIMAL(12, 2)),  CAST(2000000 AS DECIMAL(12, 2))),
    ('Tinggi', CAST(2000000 AS DECIMAL(12, 2)), CAST(NULL AS DECIMAL(12, 2))),
    ('Kritis', CAST(2000000 AS DECIMAL(12, 2)), CAST(NULL AS DECIMAL(12, 2)))
) AS s (nama_level, batas_min_piutang, batas_max_piutang)
ON t.nama_level = s.nama_level
WHEN MATCHED THEN UPDATE SET batas_min_piutang = s.batas_min_piutang, batas_max_piutang = s.batas_max_piutang
WHEN NOT MATCHED THEN INSERT (nama_level, batas_min_piutang, batas_max_piutang)
     VALUES (s.nama_level, s.batas_min_piutang, s.batas_max_piutang);
GO

-- >>> seeds/02_admins.sql
-- Seed akun awal (HANYA UNTUK DEVELOPMENT / DEMO).
-- Password awal semua akun: SekarMelati#2026  (bcrypt cost 12). GANTI sebelum production.
-- Pemilik = Sukamto, Admin = Emy (FSD 1.1), Kasir = Kasir.
IF NOT EXISTS (SELECT 1 FROM dbo.admins WHERE username = 'sukamto')
    INSERT INTO dbo.admins (username, password_hash, full_name, role)
    VALUES ('sukamto', '$2b$12$s1BQEHcYrG5MtpzLFRfXreTY7n3n3SvTNMbdWw3EVjV2a7muyLa/2', 'Sukamto', 'Pemilik');

IF NOT EXISTS (SELECT 1 FROM dbo.admins WHERE username = 'emy')
    INSERT INTO dbo.admins (username, password_hash, full_name, role)
    VALUES ('emy', '$2b$12$grqvW1Xx9/CVXAyQ7VBsdeOEQYXVebRESrVvUQEIL87.ji5kj0nE.', 'Emy', 'Admin');

IF NOT EXISTS (SELECT 1 FROM dbo.admins WHERE username = 'kasir')
    INSERT INTO dbo.admins (username, password_hash, full_name, role)
    VALUES ('kasir', '$2b$12$grqvW1Xx9/CVXAyQ7VBsdeOEQYXVebRESrVvUQEIL87.ji5kj0nE.', 'Kasir', 'Kasir');
GO


-- ======================================================================
-- 7. SECURITY (audit_logs append-only)
-- ======================================================================

-- >>> security/audit_logs_permissions.sql
-- TSD 6.2: audit_logs append-only. User aplikasi hanya boleh INSERT dan SELECT.
-- Isi @app_user dengan user database yang dipakai backend (DB_USER di .env), lalu jalankan.
-- Admin tidak pernah di-DELETE (soft delete lewat is_active), sehingga FK ON DELETE SET NULL
-- tidak berbenturan dengan DENY ini.
DECLARE @app_user SYSNAME = N'ini tolong di ganti ganti ya, itu yang di .env DB_USER';   -- <-- ganti sesuai DB_USER
DECLARE @sql NVARCHAR(MAX);

IF USER_ID(@app_user) IS NULL
BEGIN
    PRINT 'User ' + @app_user + ' tidak ditemukan di database ini; permission tidak diubah.';
END
ELSE
BEGIN
    SET @sql = N'GRANT INSERT, SELECT ON dbo.audit_logs TO ' + QUOTENAME(@app_user) + N';
                 DENY UPDATE, DELETE ON dbo.audit_logs TO ' + QUOTENAME(@app_user) + N';';
    EXEC sys.sp_executesql @sql;
END
GO


-- ======================================================================
-- 8. MIGRASI (opsional) - taruh ALTER TABLE untuk tabel yang sudah ada di sini
-- ======================================================================

-- Contoh (idempotent):
-- IF COL_LENGTH(N'dbo.customers', N'alamat') IS NULL
--     ALTER TABLE dbo.customers ADD alamat VARCHAR(255) NULL;
-- GO

PRINT 'sekar_melati_db: install/alter selesai.';
GO
