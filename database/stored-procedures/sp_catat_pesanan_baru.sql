<<<<<<< Updated upstream
-- SP 3: sp_catat_pesanan_baru (TSD 5.1)
CREATE OR ALTER PROCEDURE dbo.sp_catat_pesanan_baru
    @admin_id UNIQUEIDENTIFIER,
    @nama_customer VARCHAR(100),
    @no_kontak VARCHAR(20),
    @items_json NVARCHAR(MAX),
    @dp DECIMAL(12, 2) = 0,
    @tenggat DATE,
    @ip_address VARCHAR(45)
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
=======
-- SP 3: sp_catat_pesanan_baru (TSD 5.1) - mendukung multi-item via JSON
CREATE OR REPLACE FUNCTION sp_catat_pesanan_baru(
    p_admin_id UUID,
    p_nama_customer VARCHAR(100),
    p_no_kontak VARCHAR(20),
    p_items_json JSONB,
    p_dp DECIMAL(12, 2) DEFAULT 0,
    p_tenggat DATE DEFAULT CURRENT_DATE,
    p_ip_address VARCHAR(45) DEFAULT NULL
)
RETURNS TABLE (
    result TEXT,
    pesanan_id UUID,
    no_pesanan VARCHAR(20),
    harga_total DECIMAL(12, 2),
    sisa_piutang DECIMAL(18, 2),
    status_pesanan VARCHAR(20)
) 
LANGUAGE plpgsql
AS $$
DECLARE
    v_hari_ini DATE := (CURRENT_TIMESTAMP AT TIME ZONE 'UTC' + INTERVAL '7 hours')::DATE;
    v_total DECIMAL(12, 2);
    v_admin_username VARCHAR(50);
    v_customer_id UUID;
    v_prefix VARCHAR(10);
    v_last_seq INT := 0;
    v_no_pesanan VARCHAR(20);
    v_pesanan_id UUID;
    v_sisa_piutang DECIMAL(18, 2);
    v_status_pesanan VARCHAR(20);
    v_invalid_count INT;
BEGIN
    -- 1. Validasi Format JSON
    IF p_items_json IS NULL OR jsonb_typeof(p_items_json) <> 'array' THEN
        RETURN QUERY SELECT 'ITEMS_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR;
        RETURN;
    END IF;

    -- 2. Validasi Isi Item (Nama kosong / NULL)
    SELECT COUNT(*)
    INTO v_invalid_count
    FROM jsonb_to_recordset(p_items_json) AS x(rincian_pesanan TEXT, kuantitas INT, harga_per_item DECIMAL(12, 2))
    WHERE TRIM(rincian_pesanan) IS NULL OR TRIM(rincian_pesanan) = '';

    IF jsonb_array_length(p_items_json) = 0 OR v_invalid_count > 0 THEN
        RETURN QUERY SELECT 'ITEMS_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR;
        RETURN;
    END IF;

    -- 3. Validasi Kuantitas
    IF EXISTS (
        SELECT 1 
        FROM jsonb_to_recordset(p_items_json) AS x(kuantitas INT)
        WHERE kuantitas IS NULL OR kuantitas <= 0
    ) THEN
        RETURN QUERY SELECT 'QTY_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR;
        RETURN;
    END IF;

    -- 4. Validasi Harga Per Item
    IF EXISTS (
        SELECT 1 
        FROM jsonb_to_recordset(p_items_json) AS x(harga_per_item DECIMAL(12, 2))
        WHERE harga_per_item IS NULL OR harga_per_item <= 0
    ) THEN
        RETURN QUERY SELECT 'PRICE_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR;
        RETURN;
    END IF;

    -- 5. Hitung Total Harga
    SELECT SUM(kuantitas::DECIMAL(12, 2) * harga_per_item)
    INTO v_total
    FROM jsonb_to_recordset(p_items_json) AS x(kuantitas INT, harga_per_item DECIMAL(12, 2));

    -- 6. Validasi Logika Bisnis (Harga, DP, Tanggal)
    IF v_total IS NULL OR v_total <= 0 THEN 
        RETURN QUERY SELECT 'PRICE_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR; 
        RETURN; 
    END IF;
    
    IF p_dp < 0 THEN 
        RETURN QUERY SELECT 'DP_NEGATIVE'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR; 
        RETURN; 
    END IF;
    
    IF p_dp > v_total THEN 
        RETURN QUERY SELECT 'DP_EXCEEDS_TOTAL'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR; 
        RETURN; 
    END IF;
    
    IF p_tenggat < v_hari_ini THEN 
        RETURN QUERY SELECT 'DUE_DATE_INVALID'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR; 
        RETURN; 
    END IF;

    -- 7. Ambil Username Admin & Set Context (Ganti SESSION_CONTEXT T-SQL dengan set_config PostgreSQL)
    SELECT username INTO v_admin_username FROM admins WHERE admin_id = p_admin_id;

    PERFORM set_config('app.admin_id', p_admin_id::TEXT, true);
    PERFORM set_config('app.admin_username', COALESCE(v_admin_username, ''), true);
    PERFORM set_config('app.ip_address', COALESCE(p_ip_address, ''), true);
>>>>>>> Stashed changes

    -- 8. Eksekusi Transaksi (Pencatatan Data)
    -- Catatan: PostgreSQL Function berjalan di dalam blok transaksi bawaan.
    SELECT customer_id INTO v_customer_id
    FROM customers
    WHERE nama_customer = p_nama_customer AND no_kontak = p_no_kontak;

    IF v_customer_id IS NULL THEN
        v_customer_id := gen_random_uuid();
        INSERT INTO customers (customer_id, nama_customer, no_kontak)
        VALUES (v_customer_id, p_nama_customer, p_no_kontak);
    END IF;

    -- Generate Nomor Pesanan Unik SM-yyMMdd-XXX
    v_prefix := 'SM-' || TO_CHAR(v_hari_ini, 'YYMMDD') || '-';

    -- Pengganti WITH (UPDLOCK, HOLDLOCK) menggunakan FOR UPDATE
    SELECT COALESCE(MAX(NULLIF(SUBSTRING(p.no_pesanan FROM 11), '')::INT), 0)
    INTO v_last_seq
    FROM pesanan p
    WHERE p.no_pesanan LIKE v_prefix || '%'
    FOR UPDATE;

    v_no_pesanan := v_prefix || LPAD((v_last_seq + 1)::TEXT, 3, '0');
    v_pesanan_id := gen_random_uuid();

    INSERT INTO pesanan (pesanan_id, no_pesanan, customer_id, admin_id, tanggal_masuk, tenggat, harga_total, status_pesanan)
    VALUES (v_pesanan_id, v_no_pesanan, v_customer_id, p_admin_id, v_hari_ini, p_tenggat, v_total, 'Belum Lunas');

    INSERT INTO item_pesanan (pesanan_id, rincian_pesanan, jumlah, harga_per_item)
    SELECT 
        v_pesanan_id, 
        LEFT(TRIM(x.rincian_pesanan), 200), 
        x.kuantitas, 
        x.harga_per_item
    FROM jsonb_to_recordset(p_items_json) AS x(rincian_pesanan TEXT, kuantitas INT, harga_per_item DECIMAL(12, 2));

    IF p_dp > 0 THEN
        INSERT INTO pembayaran (pesanan_id, admin_id, tanggal_bayar, jumlah, jenis_pembayaran)
        VALUES (
            v_pesanan_id, 
            p_admin_id, 
            v_hari_ini, 
            p_dp, 
            CASE WHEN p_dp = v_total THEN 'Pelunasan' ELSE 'DP' END
        );
    END IF;

    v_sisa_piutang := fn_hitung_sisa_piutang(v_pesanan_id);
    
    SELECT p.status_pesanan INTO v_status_pesanan 
    FROM pesanan p 
    WHERE p.pesanan_id = v_pesanan_id;

<<<<<<< Updated upstream
        INSERT INTO item_pesanan (pesanan_id, rincian_pesanan, jumlah, harga_per_item)
        VALUES (@pesanan_id, @rincian_pesanan, @kuantitas, @harga_per_item);
=======
    RETURN QUERY 
    SELECT 
        'SUCCESS'::TEXT,
        v_pesanan_id,
        v_no_pesanan,
        v_total,
        v_sisa_piutang,
        v_status_pesanan;
>>>>>>> Stashed changes

EXCEPTION WHEN OTHERS THEN
    -- Mengembalikan SYSTEM_ERROR saat terjadi kesalahan saat penulisan data
    RETURN QUERY SELECT 'SYSTEM_ERROR'::TEXT, NULL::UUID, NULL::VARCHAR, NULL::DECIMAL, NULL::DECIMAL, NULL::VARCHAR;
END;
<<<<<<< Updated upstream
GO
=======
$$;
>>>>>>> Stashed changes
