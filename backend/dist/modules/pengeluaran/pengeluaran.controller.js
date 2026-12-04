import { AppError, ERRORS } from '../../constants/error-codes';
import { sendPaginated, sendSuccess } from '../../utils/response';
import * as pengeluaranService from './pengeluaran.service';
export async function list(req, res) {
    const { data, meta } = await pengeluaranService.listPengeluaran(req.validated.query);
    sendPaginated(res, data, meta, 'Daftar pengeluaran berhasil dimuat');
}
export async function create(req, res) {
    if (!req.user)
        throw new AppError(ERRORS.AUTH_REQUIRED);
    const data = await pengeluaranService.createPengeluaran(req.validated.body, req.user.adminId, req.clientIp, req.userAgent);
    sendSuccess(res, data, 'Pengeluaran berhasil dicatat', 201);
}
//# sourceMappingURL=pengeluaran.controller.js.map