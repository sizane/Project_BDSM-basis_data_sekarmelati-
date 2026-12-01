-- Pengganti SESSION_CONTEXT SQL Server (sp_set_session_context / SESSION_CONTEXT(N'...')).
-- Konteks disimpan sebagai setting sesi 'app.admin_id', 'app.admin_username', 'app.ip_address'
-- dengan is_local = true: berlaku hanya sampai transaksi selesai. Ini penting karena koneksi
-- dipakai ulang oleh connection pool; konteks permanen akan bocor ke request pengguna lain.
-- Catatan: setelah setting lokal berakhir, current_setting() mengembalikan '' (bukan NULL),
-- maka semua pembacaan memakai NULLIF(..., '').

CREATE OR REPLACE FUNCTION fn_set_konteks_sesi(
    p_admin_id UUID,
    p_admin_username VARCHAR,
    p_ip_address VARCHAR
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM set_config('app.admin_id',       COALESCE(p_admin_id::text, ''),       true);
    PERFORM set_config('app.admin_username', COALESCE(p_admin_username, ''),       true);
    PERFORM set_config('app.ip_address',     COALESCE(p_ip_address, ''),           true);
END;
$$;

-- Setara TRY_CAST(SESSION_CONTEXT(N'admin_id') AS UNIQUEIDENTIFIER): NULL bila kosong / tidak valid.
CREATE OR REPLACE FUNCTION fn_ctx_admin_id()
RETURNS UUID
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_text TEXT;
BEGIN
    v_text := NULLIF(current_setting('app.admin_id', true), '');
    RETURN v_text::uuid;
EXCEPTION
    WHEN invalid_text_representation THEN
        RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION fn_ctx_admin_username()
RETURNS VARCHAR
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(NULLIF(current_setting('app.admin_username', true), ''), 'system')::varchar;
$$;

CREATE OR REPLACE FUNCTION fn_ctx_ip_address()
RETURNS VARCHAR
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(NULLIF(current_setting('app.ip_address', true), ''), 'unknown')::varchar;
$$;
