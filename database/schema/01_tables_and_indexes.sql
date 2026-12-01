-- Skema PostgreSQL (>= 14) untuk Sekar Melati.
-- Database dibuat terpisah (PostgreSQL tidak punya USE):  createdb sekar_melati_db
-- Lalu jalankan semua skrip lewat install.sql.
--
-- Pemetaan tipe dari SQL Server:
--   UNIQUEIDENTIFIER -> UUID (gen_random_uuid())     BIT           -> BOOLEAN
--   DATETIME2        -> TIMESTAMPTZ (disimpan UTC)   NVARCHAR(MAX) -> JSONB (kolom audit)
--   SYSUTCDATETIME() -> now()
-- Tanggal bisnis memakai zona Asia/Jakarta (WIB), menggantikan DATEADD(HOUR, 7, ...).

-- 1. Tabel admins (TSD 4.3a & TSD 5.1 sp_catat_percobaan_login)
CREATE TABLE admins (
    admin_id UUID NOT NULL DEFAULT gen_random_uuid(),
    username VARCHAR(50) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    role VARCHAR(20) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    failed_login_count INT NOT NULL DEFAULT 0,
    locked_until TIMESTAMPTZ NULL,
    last_login_at TIMESTAMPTZ NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_admins PRIMARY KEY (admin_id),
    CONSTRAINT ck_admins_role CHECK (role IN ('Pemilik', 'Admin'))
);
-- SQL Server (collation default) tidak membedakan huruf besar/kecil pada username.
-- PostgreSQL membedakan, jadi keunikan dan pencarian username memakai lower(username).
CREATE UNIQUE INDEX uq_admins_username ON admins (lower(username));

-- 2. Tabel revoked_tokens (TSD 3.3b & TSD 6.2)
CREATE TABLE revoked_tokens (
    jti VARCHAR(100) NOT NULL,
    admin_id UUID NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_revoked_tokens PRIMARY KEY (jti),
    CONSTRAINT fk_revoked_tokens_admin FOREIGN KEY (admin_id) REFERENCES admins (admin_id) ON DELETE SET NULL
);

-- 3. Tabel customers (TSD 4.3b)
CREATE TABLE customers (
    customer_id UUID NOT NULL DEFAULT gen_random_uuid(),
    nama_customer VARCHAR(100) NOT NULL,
    no_kontak VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_customers PRIMARY KEY (customer_id)
);

-- 4. Tabel pesanan (TSD 4.3c & TSD 5.4 trg_update_status_pesanan)
CREATE TABLE pesanan (
    pesanan_id UUID NOT NULL DEFAULT gen_random_uuid(),
    no_pesanan VARCHAR(20) NOT NULL,
    customer_id UUID NOT NULL,
    admin_id UUID NOT NULL,
    tanggal_masuk DATE NOT NULL DEFAULT (timezone('Asia/Jakarta', now()))::date,
    tenggat DATE NOT NULL,
    harga_total NUMERIC(12, 2) NOT NULL,
    status_pesanan VARCHAR(20) NOT NULL DEFAULT 'Belum Lunas',
    tanggal_lunas DATE NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_pesanan PRIMARY KEY (pesanan_id),
    CONSTRAINT uq_pesanan_no_pesanan UNIQUE (no_pesanan),
    CONSTRAINT fk_pesanan_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id),
    CONSTRAINT fk_pesanan_admin FOREIGN KEY (admin_id) REFERENCES admins (admin_id),
    CONSTRAINT ck_pesanan_harga_total CHECK (harga_total > 0),
    CONSTRAINT ck_pesanan_status CHECK (status_pesanan IN ('Belum Lunas', 'Lunas')),
    CONSTRAINT ck_pesanan_tenggat CHECK (tenggat >= tanggal_masuk)
);

-- 5. Tabel item_pesanan (TSD 4.3d)
CREATE TABLE item_pesanan (
    item_id UUID NOT NULL DEFAULT gen_random_uuid(),
    pesanan_id UUID NOT NULL,
    rincian_pesanan VARCHAR(200) NOT NULL,
    jumlah INT NOT NULL,
    harga_per_item NUMERIC(12, 2) NOT NULL,
    CONSTRAINT pk_item_pesanan PRIMARY KEY (item_id),
    CONSTRAINT fk_item_pesanan_pesanan FOREIGN KEY (pesanan_id) REFERENCES pesanan (pesanan_id) ON DELETE CASCADE,
    CONSTRAINT ck_item_pesanan_jumlah CHECK (jumlah > 0),
    CONSTRAINT ck_item_pesanan_harga CHECK (harga_per_item > 0)
);

-- 6. Tabel pembayaran (TSD 4.3e)
CREATE TABLE pembayaran (
    pembayaran_id UUID NOT NULL DEFAULT gen_random_uuid(),
    pesanan_id UUID NOT NULL,
    admin_id UUID NOT NULL,
    tanggal_bayar DATE NOT NULL DEFAULT (timezone('Asia/Jakarta', now()))::date,
    jumlah NUMERIC(12, 2) NOT NULL,
    jenis_pembayaran VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_pembayaran PRIMARY KEY (pembayaran_id),
    CONSTRAINT fk_pembayaran_pesanan FOREIGN KEY (pesanan_id) REFERENCES pesanan (pesanan_id),
    CONSTRAINT fk_pembayaran_admin FOREIGN KEY (admin_id) REFERENCES admins (admin_id),
    CONSTRAINT ck_pembayaran_jumlah CHECK (jumlah > 0),
    CONSTRAINT ck_pembayaran_jenis CHECK (jenis_pembayaran IN ('DP', 'Cicilan', 'Pelunasan'))
);

-- 7. Tabel pengeluaran (TSD 4.3f)
CREATE TABLE pengeluaran (
    pengeluaran_id UUID NOT NULL DEFAULT gen_random_uuid(),
    admin_id UUID NOT NULL,
    tanggal_pengeluaran DATE NOT NULL,
    kategori_pengeluaran VARCHAR(20) NOT NULL,
    jumlah NUMERIC(12, 2) NOT NULL,
    keterangan VARCHAR(255) NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_pengeluaran PRIMARY KEY (pengeluaran_id),
    CONSTRAINT fk_pengeluaran_admin FOREIGN KEY (admin_id) REFERENCES admins (admin_id),
    CONSTRAINT ck_pengeluaran_kategori CHECK (kategori_pengeluaran IN ('Bahan Baku', 'Upah Jahit', 'Listrik', 'Lain-lain')),
    CONSTRAINT ck_pengeluaran_jumlah CHECK (jumlah > 0)
);

-- 8. Tabel level_utang (TSD 4.3g)
CREATE TABLE level_utang (
    level_id UUID NOT NULL DEFAULT gen_random_uuid(),
    nama_level VARCHAR(20) NOT NULL,
    batas_min_piutang NUMERIC(12, 2) NOT NULL,
    batas_max_piutang NUMERIC(12, 2) NULL,
    CONSTRAINT pk_level_utang PRIMARY KEY (level_id),
    CONSTRAINT uq_level_utang_nama UNIQUE (nama_level),
    CONSTRAINT ck_level_utang_nama CHECK (nama_level IN ('Rendah', 'Sedang', 'Tinggi', 'Kritis'))
);

-- 9. Tabel audit_logs (TSD 6.3 - Append-Only; izin diatur di security/audit_logs_permissions.sql)
-- old_values / new_values bertipe JSONB, sehingga CHECK (ISJSON(...) = 1) tidak diperlukan lagi.
CREATE TABLE audit_logs (
    log_id UUID NOT NULL DEFAULT gen_random_uuid(),
    admin_id UUID NULL,
    admin_username VARCHAR(50) NOT NULL,
    action_type VARCHAR(50) NOT NULL,
    resource_type VARCHAR(50) NULL,
    resource_id UUID NULL,
    old_values JSONB NULL,
    new_values JSONB NULL,
    ip_address VARCHAR(45) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_audit_logs PRIMARY KEY (log_id),
    CONSTRAINT fk_audit_logs_admin FOREIGN KEY (admin_id) REFERENCES admins (admin_id) ON DELETE SET NULL
);

-- Indexing Strategy (TSD 4.3)
CREATE INDEX ix_pesanan_customer_id ON pesanan (customer_id);
CREATE INDEX ix_pesanan_status_pesanan ON pesanan (status_pesanan);
CREATE INDEX ix_pembayaran_pesanan_id ON pembayaran (pesanan_id);
CREATE INDEX ix_audit_logs_admin_id ON audit_logs (admin_id);
CREATE INDEX ix_audit_logs_created_at ON audit_logs (created_at DESC);
CREATE INDEX ix_revoked_tokens_expires_at ON revoked_tokens (expires_at);
