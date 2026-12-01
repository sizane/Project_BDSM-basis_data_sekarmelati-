-- TSD 6.2: audit_logs append-only. User aplikasi hanya boleh INSERT dan SELECT.
-- PostgreSQL tidak punya DENY: hak yang tidak diberikan otomatis ditolak.
-- Jalankan lewat psql:
--   psql -d sekar_melati_db -v app_user=sekar_app -f security/audit_logs_permissions.sql
-- (app_user = DB_USER di backend/.env; bila tidak diisi dipakai 'sekar_app'.)
-- Role-nya dibuat dulu, mis.:  CREATE ROLE sekar_app LOGIN PASSWORD '...';
-- Admin tidak pernah di-DELETE (soft delete lewat is_active), sehingga FK ON DELETE SET NULL
-- tidak berbenturan dengan pembatasan ini.
\if :{?app_user}
\else
    \set app_user sekar_app
\endif

SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app_user') AS role_ada \gset

\if :role_ada
    GRANT USAGE ON SCHEMA public TO :"app_user";
    GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO :"app_user";
    REVOKE UPDATE, DELETE, TRUNCATE ON audit_logs FROM :"app_user";
    \echo Izin diterapkan untuk :app_user (audit_logs: hanya SELECT dan INSERT).
\else
    \echo Role :app_user tidak ditemukan; izin tidak diubah. Buat role-nya lalu jalankan ulang skrip ini.
\endif
