import { p, runProc, runQuery, sql } from '../../config/database';
import { AppError, ERRORS } from '../../constants/error-codes';
import { signToken } from '../../utils/jwt';
import { compareAgainstDummy, comparePassword } from '../../utils/password';
import { tulisAuditLog } from '../audit-log/audit.service';
import { clearActiveSession, setActiveSession } from './session-store';
const LOCK_CHECK_SQL = `CASE WHEN locked_until IS NOT NULL AND locked_until > SYSUTCDATETIME() THEN 1 ELSE 0 END`;
async function isLocked(adminId) {
    const r = await runQuery(`SELECT ${LOCK_CHECK_SQL} AS is_locked FROM dbo.admins WHERE admin_id = @admin_id`, [p.uuid('admin_id', adminId)]);
    return r.recordset[0]?.is_locked === 1;
}
/**
 * FSD-2.1 Login.
 * - Verifikasi bcrypt dilakukan di sini; penghitung gagal & lockout 15 menit (3x gagal)
 *   dikelola sp_catat_percobaan_login. Trigger trg_audit_login mencatat hasilnya ke audit log.
 * - Akun yang masih terkunci ditolak SEBELUM memanggil SP agar masa kunci tidak diperpanjang.
 * - Pesan gagal selalu generik (ERR-AUTH-02), tidak membedakan username salah / password salah / akun nonaktif.
 */
export class AuthService {
    async login(username, password, ip, userAgent = null) {
        const found = await runQuery(`SELECT admin_id, username, password_hash, full_name, role, is_active, ${LOCK_CHECK_SQL} AS is_locked
         FROM dbo.admins
        WHERE username = @username`, [p.varchar('username', username, 50)]);
        const admin = found.recordset[0];
        if (!admin) {
            // Username tidak dikenal: tidak ada baris admins untuk di-UPDATE, jadi dicatat langsung.
            await compareAgainstDummy(password);
            await clearActiveSession(user.adminId, user.jti);
            await tulisAuditLog({
                adminId: null,
                adminUsername: username,
                actionType: 'LOGIN_FAILED',
                resourceType: 'Autentikasi',
                newValues: { reason: 'username_tidak_dikenal' },
                ipAddress: ip,
                userAgent,
            });
            throw new AppError(ERRORS.AUTH_INVALID);
        }
        if (admin.is_locked === 1) {
            await clearActiveSession(user.adminId, user.jti);
            await tulisAuditLog({
                adminId: admin.admin_id,
                adminUsername: admin.username,
                actionType: 'LOGIN_FAILED',
                resourceType: 'Autentikasi',
                newValues: { reason: 'akun_terkunci' },
                ipAddress: ip,
                userAgent,
            });
            throw new AppError(ERRORS.LOCKED);
        }
        const passwordMatches = await comparePassword(password, admin.password_hash);
        if (!passwordMatches || !admin.is_active) {
            if (admin.is_active) {
                await runProc('sp_catat_percobaan_login', [
                    p.varchar('username', admin.username, 50),
                    p.bit('success', false),
                    p.varchar('ip_address', ip, 45),
                    p.varchar('user_agent', userAgent, 500),
                ]);
                if (await isLocked(admin.admin_id))
                    throw new AppError(ERRORS.LOCKED);
            }
            else {
                await clearActiveSession(user.adminId, user.jti);
                await tulisAuditLog({
                    adminId: admin.admin_id,
                    adminUsername: admin.username,
                    actionType: 'LOGIN_FAILED',
                    resourceType: 'Autentikasi',
                    newValues: { reason: 'akun_nonaktif' },
                    ipAddress: ip,
                    userAgent,
                });
            }
            throw new AppError(ERRORS.AUTH_INVALID);
        }
        await runProc('sp_catat_percobaan_login', [
            p.varchar('username', admin.username, 50),
            p.bit('success', true),
            p.varchar('ip_address', ip, 45),
            p.varchar('user_agent', userAgent, 500),
        ]);
        const { token, jti, expiresIn } = signToken({ adminId: admin.admin_id, role: admin.role, username: admin.username });
        await setActiveSession(admin.admin_id, jti);
        return {
            token,
            expires_in: expiresIn,
            admin: { id: admin.admin_id, full_name: admin.full_name, username: admin.username, role: admin.role },
        };
    }
    /**
     * Logout: jti token dicatat ke revoked_tokens (dicek authenticate sampai token kedaluwarsa)
     * dan LOGOUT ditulis ke audit log. Token yang sudah lewat masa berlakunya dibersihkan sekalian.
     */
    async logout(user, ip, userAgent = null) {
        await runQuery(`BEGIN TRY
         IF NOT EXISTS (SELECT 1 FROM dbo.revoked_tokens WHERE jti = @jti)
           INSERT INTO dbo.revoked_tokens (jti, admin_id, expires_at) VALUES (@jti, @admin_id, @expires_at);
       END TRY
       BEGIN CATCH
         IF ERROR_NUMBER() NOT IN (2627, 2601) THROW;  -- logout ganda bersamaan: abaikan duplikat
       END CATCH;
       DELETE FROM dbo.revoked_tokens WHERE expires_at < SYSUTCDATETIME();`, [
            p.varchar('jti', user.jti, 64),
            p.uuid('admin_id', user.adminId),
            { name: 'expires_at', type: sql.DateTime2(7), value: new Date(user.exp * 1000) },
        ]);
        await clearActiveSession(user.adminId, user.jti);
        await tulisAuditLog({
            adminId: user.adminId,
            adminUsername: user.username,
            actionType: 'LOGOUT',
            resourceType: 'Autentikasi',
            ipAddress: ip,
            userAgent,
        });
    }
}
const authService = new AuthService();
export const login = authService.login.bind(authService);
export const logout = authService.logout.bind(authService);
//# sourceMappingURL=auth.service.js.map