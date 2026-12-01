-- trg_audit_pembayaran (TSD 5.4): PAYMENT_CREATED ke audit_logs.
-- Identitas pelaku dibaca dari konteks sesi (lihat functions/fn_konteks_sesi.sql).
CREATE OR REPLACE FUNCTION fn_trg_audit_pembayaran()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
    VALUES (
        fn_ctx_admin_id(),
        fn_ctx_admin_username(),
        'PAYMENT_CREATED',
        'pembayaran',
        NEW.pembayaran_id,
        NULL,
        jsonb_build_object(
            'pesanan_id', NEW.pesanan_id,
            'jumlah', NEW.jumlah,
            'jenis_pembayaran', NEW.jenis_pembayaran
        ),
        fn_ctx_ip_address()
    );
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_pembayaran ON pembayaran;
CREATE TRIGGER trg_audit_pembayaran
    AFTER INSERT ON pembayaran
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_audit_pembayaran();
