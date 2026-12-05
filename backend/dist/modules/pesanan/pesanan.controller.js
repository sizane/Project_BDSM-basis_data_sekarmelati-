import { AppError, ERRORS } from '../../constants/error-codes';
import { logger } from '../../utils/logger';
import { sendPaginated, sendSuccess } from '../../utils/response';
import { generateNotaPdf } from '../laporan/pdf-generator.service';
import * as pesananService from './pesanan.service';
function requireUser(req) {
    if (!req.user)
        throw new AppError(ERRORS.AUTH_REQUIRED);
    return req.user;
}
export async function list(req, res) {
    const { data, meta } = await pesananService.listPesanan(req.validated.query);
    sendPaginated(res, data, meta, data.length === 0 ? 'Belum ada data pesanan.' : 'Daftar pesanan berhasil dimuat');
}
export async function detail(req, res) {
    const data = await pesananService.getPesananDetail(req.validated.params.id);
    sendSuccess(res, data, 'Detail pesanan berhasil dimuat');
}
export async function create(req, res) {
    const user = requireUser(req);
    const data = await pesananService.createPesanan(req.validated.body, user.adminId, req.clientIp, req.userAgent);
    sendSuccess(res, data, 'Pesanan berhasil dibuat', 201);
}
export async function update(req, res) {
    requireUser(req);
    const data = await pesananService.updatePesanan(req.validated.params.id, req.validated.body, req.dbContext);
    sendSuccess(res, data, 'Pesanan berhasil diperbarui');
}
export async function catatPembayaran(req, res) {
    const user = requireUser(req);
    const data = await pesananService.catatPembayaran(req.validated.params.id, req.validated.body, user.adminId, req.clientIp, req.userAgent);
    sendSuccess(res, data, 'Pembayaran berhasil dicatat');
}
export async function cetakNota(req, res) {
    const user = requireUser(req);
    const detail = await pesananService.getPesananDetail(req.validated.params.id);
    const customer = detail.customer;
    const notaData = {
        no_pesanan: String(detail.no_pesanan ?? ''),
        tanggal_masuk: String(detail.tanggal_masuk ?? ''),
        tenggat: String(detail.tenggat ?? ''),
        nama_customer: customer?.nama_customer ?? String(detail.nama_customer ?? ''),
        no_kontak: customer?.no_kontak ?? '',
        dicatat_oleh: String(detail.dicatat_oleh ?? user.fullName),
        harga_total: Number(detail.harga_total ?? 0),
        total_dibayar: Number(detail.total_dibayar ?? 0),
        sisa_piutang: Number(detail.sisa_piutang ?? 0),
        status_pesanan: String(detail.status_pesanan ?? ''),
        items: detail.items ?? [],
    };
    let buffer;
    try {
        buffer = await generateNotaPdf(notaData, user.fullName);
    }
    catch (err) {
        logger.error('Gagal membuat PDF nota pesanan', err);
        throw new AppError(ERRORS.SYS_PDF, undefined, { cause: err });
    }
    const safeNo = notaData.no_pesanan.replace(/[^a-zA-Z0-9_-]/g, '-') || 'pesanan';
    res
        .status(200)
        .set({
        'Content-Type': 'application/pdf',
        'Content-Disposition': `attachment; filename="nota-${safeNo}.pdf"`,
        'Content-Length': String(buffer.length),
        'Cache-Control': 'no-store',
    })
        .end(buffer);
}
//# sourceMappingURL=pesanan.controller.js.map