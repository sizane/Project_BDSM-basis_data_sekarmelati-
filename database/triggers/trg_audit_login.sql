-- trg_audit_login (TSD 5.4): login berhasil, gagal, dan lockout dicatat dari perubahan tabel admins
-- yang dilakukan sp_catat_percobaan_login. IP dari konteks sesi 'app.ip_address'.
-- action_type: LOGIN_SUCCESS | LOGIN_FAILED | LOGIN_LOCKED (selaras dengan filter 'LOGIN%' di backend).
-- Kegagalan menulis log tidak boleh membatalkan login: error ditelan (setara TRY...CATCH).
-- UPDATE(col) di SQL Server -> "AFTER UPDATE OF col" di PostgreSQL.
CREATE OR REPLACE FUNCTION fn_trg_audit_login()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_aksi  VARCHAR(50);
    v_hasil VARCHAR(20);
BEGIN
    -- "IS NOT TRUE" supaya hasil NULL diperlakukan sama seperti WHERE di T-SQL (baris dilewati).
    IF (
        NEW.last_login_at > COALESCE(OLD.last_login_at, '-infinity'::timestamptz)
        OR (NEW.failed_login_count <> OLD.failed_login_count AND NEW.failed_login_count > 0)
        OR (NEW.locked_until IS NOT NULL AND (OLD.locked_until IS NULL OR NEW.locked_until <> OLD.locked_until))
    ) IS NOT TRUE THEN
        RETURN NULL;
    END IF;

    IF NEW.last_login_at > COALESCE(OLD.last_login_at, '-infinity'::timestamptz) THEN
        v_aksi := 'LOGIN_SUCCESS';
        v_hasil := 'Berhasil';
    ELSIF NEW.locked_until IS NOT NULL AND (OLD.locked_until IS NULL OR NEW.locked_until <> OLD.locked_until) THEN
        v_aksi := 'LOGIN_LOCKED';
        v_hasil := 'Terkunci';
    ELSE
        v_aksi := 'LOGIN_FAILED';
        v_hasil := 'Gagal';
    END IF;

    BEGIN
        INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
        VALUES (
            NEW.admin_id,
            NEW.username,
            v_aksi,
            'Autentikasi',
            NEW.admin_id,
            NULL,
            jsonb_build_object('hasil', v_hasil, 'percobaan_gagal', NEW.failed_login_count),
            fn_ctx_ip_address()
        );
    EXCEPTION
        WHEN OTHERS THEN
            -- Sengaja ditelan: proses login tetap berjalan.
            RAISE WARNING 'trg_audit_login gagal menulis audit log: % (%)', SQLERRM, SQLSTATE;
    END;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_login ON admins;
CREATE TRIGGER trg_audit_login
    AFTER UPDATE OF last_login_at, failed_login_count, locked_until ON admins
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_audit_login();
