import nodemailer, {} from 'nodemailer';
import { env } from '../config/env';
/** Email hanya bisa dikirim bila SMTP, pengirim, dan minimal satu penerima pemilik sudah diatur. */
export function isMailConfigured() {
    return Boolean(env.SMTP_HOST && env.MAIL_FROM && env.OWNER_EMAIL.length > 0);
}
let transporter = null;
function getTransporter() {
    transporter ??= nodemailer.createTransport({
        host: env.SMTP_HOST,
        port: env.SMTP_PORT,
        secure: env.SMTP_SECURE,
        auth: env.SMTP_USER ? { user: env.SMTP_USER, pass: env.SMTP_PASS ?? '' } : undefined,
        connectionTimeout: 10_000,
        greetingTimeout: 10_000,
        socketTimeout: 20_000,
    });
    return transporter;
}
export async function sendMail(message) {
    await getTransporter().sendMail({
        from: env.MAIL_FROM,
        to: message.to,
        subject: message.subject,
        html: message.html,
        text: message.text,
    });
}
/** s***o@gmail.com: cukup untuk memastikan tujuan tanpa membuka alamat lengkap ke semua pengguna. */
export function maskEmail(email) {
    const [local = '', domain = ''] = email.split('@');
    if (local.length <= 2)
        return `${local[0] ?? ''}***@${domain}`;
    return `${local[0]}***${local[local.length - 1]}@${domain}`;
}
export function escapeHtml(input) {
    return input.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
}
//# sourceMappingURL=mailer.js.map