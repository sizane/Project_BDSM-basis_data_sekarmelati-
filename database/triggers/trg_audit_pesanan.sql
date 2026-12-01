-- trg_audit_pesanan (TSD 5.4): ORDER_CREATED / ORDER_UPDATED ke audit_logs.
-- Identitas pelaku dibaca dari konteks sesi yang di-set oleh stored procedure / backend.
CREATE OR REPLACE FUNCTION fn_trg_audit_pesanan()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
        VALUES (
            fn_ctx_admin_id(),
            fn_ctx_admin_username(),
            'ORDER_CREATED',
            'pesanan',
            NEW.pesanan_id,
            NULL,
            jsonb_build_object('no_pesanan', NEW.no_pesanan, 'harga_total', NEW.harga_total, 'status_pesanan', NEW.status_pesanan),
            fn_ctx_ip_address()
        );
    ELSE
        INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
        VALUES (
            fn_ctx_admin_id(),
            fn_ctx_admin_username(),
            'ORDER_UPDATED',
            'pesanan',
            NEW.pesanan_id,
            jsonb_build_object('no_pesanan', OLD.no_pesanan, 'harga_total', OLD.harga_total, 'status_pesanan', OLD.status_pesanan),
            jsonb_build_object('no_pesanan', NEW.no_pesanan, 'harga_total', NEW.harga_total, 'status_pesanan', NEW.status_pesanan),
            fn_ctx_ip_address()
        );
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_pesanan ON pesanan;
CREATE TRIGGER trg_audit_pesanan
    AFTER INSERT OR UPDATE ON pesanan
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_audit_pesanan();
