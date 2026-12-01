-- SP 2: sp_catat_percobaan_login (TSD 5.1)
-- Dipanggil:  CALL sp_catat_percobaan_login(username, success, ip);
CREATE OR REPLACE PROCEDURE sp_catat_percobaan_login(
    p_username VARCHAR,
    p_success BOOLEAN,
    p_ip_address VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin_id UUID;
BEGIN
    SELECT a.admin_id INTO v_admin_id
      FROM admins a
     WHERE lower(a.username) = lower(p_username);
    IF v_admin_id IS NULL THEN
        RETURN;
    END IF;

    -- Hanya IP yang perlu diketahui trg_audit_login.
    PERFORM set_config('app.ip_address', COALESCE(p_ip_address, ''), true);

    IF p_success THEN
        UPDATE admins
           SET failed_login_count = 0,
               locked_until = NULL,
               last_login_at = now()
         WHERE admin_id = v_admin_id;
    ELSE
        UPDATE admins
           SET failed_login_count = CASE
                   WHEN locked_until IS NOT NULL AND locked_until <= now() THEN 1
                   ELSE failed_login_count + 1
               END,
               locked_until = CASE
                   WHEN (CASE WHEN locked_until IS NOT NULL AND locked_until <= now() THEN 1 ELSE failed_login_count + 1 END) >= 3
                       THEN now() + interval '15 minutes'
                   ELSE NULL
               END
         WHERE admin_id = v_admin_id;
    END IF;
END;
$$;
