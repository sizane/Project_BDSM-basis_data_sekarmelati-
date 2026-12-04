import { p, runQuery } from '../../config/database';
import { escapeLike } from '../../utils/sanitizer';
import { formatSqlDate, toSqlDate } from '../../utils/date';
import { buildMeta, offsetOf } from '../../utils/response';
/** FSD-2.6: pencarian riwayat transaksi lewat view v_riwayat_transaksi (read-only, BR-17). */
export class TransaksiService {
    async listRiwayatTransaksi(query) {
        const where = [];
        const params = [];
        if (query.keyword) {
            where.push(`(nama_customer LIKE @keyword ESCAPE '!' OR no_pesanan LIKE @keyword ESCAPE '!')`);
            params.push(p.varchar('keyword', `%${escapeLike(query.keyword)}%`, 110));
        }
        if (query.tanggal_awal) {
            where.push('tanggal_masuk >= @awal');
            params.push(p.date('awal', toSqlDate(query.tanggal_awal)));
        }
        if (query.tanggal_akhir) {
            where.push('tanggal_masuk <= @akhir');
            params.push(p.date('akhir', toSqlDate(query.tanggal_akhir)));
        }
        const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
        const count = await runQuery(`SELECT COUNT(*) AS total FROM dbo.v_riwayat_transaksi ${whereSql}`, params);
        const rows = await runQuery(`SELECT pesanan_id, no_pesanan, nama_customer, tanggal_masuk, harga_total,
              total_paid, remaining_debt, status_pesanan
         FROM dbo.v_riwayat_transaksi
         ${whereSql}
        ORDER BY tanggal_masuk DESC, no_pesanan DESC
       OFFSET @offset ROWS FETCH NEXT @limit ROWS ONLY`, [...params, p.int('offset', offsetOf(query.page, query.per_page)), p.int('limit', query.per_page)]);
        return {
            data: rows.recordset.map((r) => ({
                pesanan_id: r.pesanan_id,
                no_pesanan: r.no_pesanan,
                nama_customer: r.nama_customer,
                tanggal: formatSqlDate(r.tanggal_masuk),
                total_harga: r.harga_total,
                total_dibayar: r.total_paid,
                sisa_piutang: r.remaining_debt,
                status_pesanan: r.status_pesanan,
            })),
            meta: buildMeta(query.page, query.per_page, count.recordset[0]?.total ?? 0),
        };
    }
}
const transaksiService = new TransaksiService();
export const listRiwayatTransaksi = transaksiService.listRiwayatTransaksi.bind(transaksiService);
//# sourceMappingURL=transaksi.service.js.map