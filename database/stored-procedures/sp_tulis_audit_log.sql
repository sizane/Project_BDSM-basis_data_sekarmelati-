-- sp_tulis_audit_log (TSD 5.1): kejadian yang tidak dicatat trigger
-- (LOGIN_FAILED tanpa baris admin, LOGOUT, ACCESS_DENIED, ROLE_CHANGED, dst.). Append-only.
-- Dipanggil:  CALL sp_tulis_audit_log(admin_id, username, action, resource_type, resource_id, new_values_text, ip);
CREATE OR REPLACE PROCEDURE sp_tulis_audit_log(
    p_admin_id UUID,
    p_admin_username VARCHAR,
    p_action_type VARCHAR,
    p_resource_type VARCHAR,
    p_resource_id UUID,
    p_new_values TEXT,
    p_ip_address VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_new_values JSONB;
BEGIN
    -- Kolom new_values bertipe JSONB; bungkus teks biasa agar log tidak ditolak.
    IF p_new_values IS NOT NULL THEN
        BEGIN
            v_new_values := p_new_values::jsonb;
        EXCEPTION
            WHEN invalid_text_representation THEN
                v_new_values := jsonb_build_object('pesan', p_new_values);
        END;
    END IF;

    INSERT INTO audit_logs (admin_id, admin_username, action_type, resource_type, resource_id, old_values, new_values, ip_address)
    VALUES (
        p_admin_id,
        COALESCE(p_admin_username, 'unknown'),
        p_action_type,
        p_resource_type,
        p_resource_id,
        NULL,
        v_new_values,
        COALESCE(p_ip_address, 'unknown')
    );
END;
$$;
