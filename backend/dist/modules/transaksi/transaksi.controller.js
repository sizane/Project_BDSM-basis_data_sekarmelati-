import { sendPaginated } from '../../utils/response';
import * as transaksiService from './transaksi.service';
export async function list(req, res) {
    const { data, meta } = await transaksiService.listRiwayatTransaksi(req.validated.query);
    sendPaginated(res, data, meta, data.length === 0 ? 'Data riwayat transaksi tidak ditemukan' : 'Riwayat transaksi berhasil dimuat');
}
//# sourceMappingURL=transaksi.controller.js.map