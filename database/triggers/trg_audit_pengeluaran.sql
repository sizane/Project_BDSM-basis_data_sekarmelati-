-- trg_audit_pengeluaran (TSD 5.4): EXPENSE_CREATED ke audit_logs.
CREATE OR REPLACE FUNCTION fn_trg_audit_pengeluaran()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
    VALUES (
        fn_ctx_admin_id(),
        fn_ctx_admin_username(),
        'EXPENSE_CREATED',
        'pengeluaran',
        NEW.pengeluaran_id,
        NULL,
        jsonb_build_object(
            'kategori_pengeluaran', NEW.kategori_pengeluaran,
            'jumlah', NEW.jumlah
        ),
        fn_ctx_ip_address()
    );
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_pengeluaran ON pengeluaran;
CREATE TRIGGER trg_audit_pengeluaran
    AFTER INSERT ON pengeluaran
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_audit_pengeluaran();
