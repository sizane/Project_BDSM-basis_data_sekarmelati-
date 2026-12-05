/**
 * Role aplikasi. Nilai string sama persis dengan kolom admins.role dan payload JWT.
 *   Pemilik = tier SuperAdmin, Admin = tier Admin, Kasir = tier Kasir, User = tier User (belum punya akses).
 * CHECK constraint di tabel admins mengizinkan 'Pemilik', 'Admin', dan 'Kasir'.
 */
export const ROLES = {
    PEMILIK: 'Pemilik',
    ADMIN: 'Admin',
    KASIR: 'Kasir',
    USER: 'User',
};
/** Role yang boleh tersimpan di tabel admins. */
export const ASSIGNABLE_ROLES = [ROLES.PEMILIK, ROLES.ADMIN, ROLES.KASIR];
export const ROLE_TIER = {
    Pemilik: 'SuperAdmin',
    Admin: 'Admin',
    Kasir: 'Kasir',
    User: 'User',
};
export function isRole(value) {
    return value === ROLES.PEMILIK || value === ROLES.ADMIN || value === ROLES.KASIR || value === ROLES.USER;
}
//# sourceMappingURL=roles.js.map