import { AppError, ERRORS } from '../../constants/error-codes';
import { sendSuccess } from '../../utils/response';
import * as authService from './auth.service';
export async function login(req, res) {
    const { username, password } = req.validated.body;
    const result = await authService.login(username, password, req.clientIp, req.userAgent);
    sendSuccess(res, result, 'Login berhasil');
}
export async function logout(req, res) {
    if (!req.user)
        throw new AppError(ERRORS.AUTH_REQUIRED);
    await authService.logout(req.user, req.clientIp, req.userAgent);
    sendSuccess(res, null, 'Logout berhasil');
}
export async function session(req, res) {
    if (!req.user)
        throw new AppError(ERRORS.AUTH_REQUIRED);
    sendSuccess(res, {
        admin_id: req.user.adminId,
        username: req.user.username,
        full_name: req.user.fullName,
        role: req.user.role,
    }, 'Sesi aktif');
}
//# sourceMappingURL=auth.controller.js.map