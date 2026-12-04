import { sendPaginated, sendSuccess } from '../../utils/response';
import * as adminService from './admin.service';
export async function list(req, res) {
    const { data, meta } = await adminService.listAdmins(req.validated.query);
    sendPaginated(res, data, meta, 'Daftar admin berhasil dimuat');
}
export async function detail(req, res) {
    const data = await adminService.getAdmin(req, req.validated.params.id);
    sendSuccess(res, data, 'Detail admin berhasil dimuat');
}
export async function create(req, res) {
    const data = await adminService.createAdmin(req, req.validated.body);
    sendSuccess(res, data, 'Admin berhasil dibuat', 201);
}
export async function updateRole(req, res) {
    const { role } = req.validated.body;
    const data = await adminService.updateRole(req, req.validated.params.id, role);
    sendSuccess(res, data, 'Role berhasil diubah');
}
//# sourceMappingURL=admin.controller.js.map