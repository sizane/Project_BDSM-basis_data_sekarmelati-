import type { PaginationMeta } from '../../types/api-response';
import type { CreatePengeluaranBody, ListPengeluaranQuery } from './pengeluaran.schema';
/** SCR-09: daftar pengeluaran, terbaru dulu. */
export declare class PengeluaranService {
    listPengeluaran(query: ListPengeluaranQuery): Promise<{
        data: unknown[];
        meta: PaginationMeta;
    }>;
    private insertSinglePengeluaran;
    /**
     * FSD-2.4: sp_catat_pengeluaran. Mendukung satu item maupun banyak item sekaligus.
     */
    createPengeluaran(body: CreatePengeluaranBody, adminId: string, ip: string, userAgent?: string | null): Promise<{
        pengeluaran_id: string | null;
        pengeluaran_ids: (string | null)[];
        count: number;
    }>;
}
export declare const listPengeluaran: (query: ListPengeluaranQuery) => Promise<{
    data: unknown[];
    meta: PaginationMeta;
}>;
export declare const createPengeluaran: (body: CreatePengeluaranBody, adminId: string, ip: string, userAgent?: string | null) => Promise<{
    pengeluaran_id: string | null;
    pengeluaran_ids: (string | null)[];
    count: number;
}>;
//# sourceMappingURL=pengeluaran.service.d.ts.map