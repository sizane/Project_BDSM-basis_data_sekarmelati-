import { useState } from 'react';
import { Link, useLocation, useParams } from 'react-router-dom';
import { Alert } from '../../components/ui/Alert';
import { StatusBadge } from '../../components/ui/Badges';
import { useAuth } from '../../context/AuthContext';
import { useApiGet } from '../../hooks/useApiGet';
import { downloadPdf } from '../../lib/download';
import { formatRupiah, formatTanggal, NAMA_BULAN } from '../../lib/format';
import type { PesananDetail } from '../../types/api';

/** SCR-05: nota pesanan (hanya baca). Pembayaran dicatat di SCR-06. */
export function DetailPesananPage() {
  const { id } = useParams<{ id: string }>();
  const { user } = useAuth();
  const canEdit = user?.role === 'Admin' || user?.role === 'Pemilik' || user?.role === 'Kasir';
  const flash = (useLocation().state as { flash?: string } | null)?.flash;
  const { data: d, loading, error, reload } = useApiGet<PesananDetail>(`/pesanan/${id}`);
  const [downloadingPdf, setDownloadingPdf] = useState(false);
  const [pdfError, setPdfError] = useState<string | null>(null);

  const handleDownloadPdf = async () => {
    if (!id) return;
    setPdfError(null);
    setDownloadingPdf(true);
    try {
      await downloadPdf(`/pesanan/${id}/nota`, {});
    } catch (err) {
      setPdfError(err instanceof Error ? err.message : 'Gagal mengunduh PDF nota');
    } finally {
      setDownloadingPdf(false);
    }
  };

  if (loading) return <div>Memuat detail pesanan...</div>;
  if (error || !d) {
    return (
      <div>
        <Alert kind="error" onRetry={reload}>{error ?? 'Pesanan tidak ditemukan.'}</Alert>
        <Link to="/pesanan" className="btn btn-secondary">Kembali ke daftar pesanan</Link>
      </div>
    );
  }

  const minNotaRows = 12;
  const emptyRowCount = Math.max(0, minNotaRows - d.items.length);
  const formatTanggalIndo = (value: string) => {
    const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(value.trim());
    if (!m) return value;
    const bulan = NAMA_BULAN[Number(m[2]) - 1];
    return bulan ? `${Number(m[3])} ${bulan} ${m[1]}` : value;
  };

  return (
    <div>
      <div className="no-print">
        <div className="page-header">
          <div>
            <h2>Nota Pesanan {d.no_pesanan}</h2>
            <p className="page-subtitle">Dicatat oleh {d.dicatat_oleh}</p>
          </div>
          <div className="toolbar no-print">
            {d.status_pesanan === 'Belum Lunas' && (
              <Link to={`/pesanan/${d.pesanan_id}/pembayaran`} className="btn btn-primary">Catat pembayaran</Link>
            )}
            {canEdit && (
              <Link to={`/pesanan/${d.pesanan_id}/edit`} className="btn btn-secondary">Edit pesanan</Link>
            )}
            <button type="button" className="btn btn-secondary" onClick={handleDownloadPdf} disabled={downloadingPdf}>
              {downloadingPdf ? 'Menyiapkan PDF...' : 'Cetak nota'}
            </button>
            <Link to="/pesanan" className="btn btn-secondary">Kembali</Link>
          </div>
        </div>

        {pdfError && <Alert kind="error">{pdfError}</Alert>}
        {flash && <Alert kind="success">{flash}</Alert>}

        <div className="grid-3">
          <div className="card">
            <div className="stat-label">Pelanggan</div>
            <div className="stat-value stat-small">{d.customer.nama_customer}</div>
            <div className="muted">{d.customer.no_kontak}</div>
          </div>
          <div className="card">
            <div className="stat-label">Tagihan</div>
            <dl className="kv">
              <div><dt>Total</dt><dd>{formatRupiah(d.harga_total)}</dd></div>
              <div><dt>Dibayar</dt><dd>{formatRupiah(d.total_dibayar)}</dd></div>
              <div><dt>Sisa piutang</dt><dd className={d.sisa_piutang > 0 ? 'text-danger' : ''}>{formatRupiah(d.sisa_piutang)}</dd></div>
            </dl>
          </div>
          <div className="card">
            <div className="stat-label">Status</div>
            <div style={{ margin: '0.4rem 0' }}><StatusBadge status={d.status_pesanan} /></div>
            <dl className="kv">
              <div><dt>Tanggal masuk</dt><dd>{formatTanggal(d.tanggal_masuk)}</dd></div>
              <div><dt>Tenggat</dt><dd>{formatTanggal(d.tenggat)}</dd></div>
              {d.tanggal_lunas && <div><dt>Lunas pada</dt><dd>{formatTanggal(d.tanggal_lunas)}</dd></div>}
            </dl>
          </div>
        </div>

        <div className="card">
          <h3 className="card-title">Rincian pesanan</h3>
          <div className="table-container">
            <table className="data-table">
              <thead><tr><th>Rincian</th><th className="num">Qty</th><th className="num">Harga per item</th><th className="num">Subtotal</th></tr></thead>
              <tbody>
                {d.items.map((item, i) => (
                  <tr key={item.item_id ?? i}>
                    <td>{item.rincian_pesanan}</td>
                    <td className="num">{item.kuantitas}</td>
                    <td className="num">{formatRupiah(item.harga_per_item)}</td>
                    <td className="num">{formatRupiah(item.subtotal)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>

        <div className="card">
          <h3 className="card-title">Riwayat pembayaran</h3>
          <div className="table-container">
            <table className="data-table">
              <thead><tr><th>Tanggal</th><th>Jenis</th><th className="num">Nominal</th></tr></thead>
              <tbody>
                {d.riwayat_pembayaran.length === 0 ? (
                  <tr><td colSpan={3} className="state-cell">Belum ada pembayaran tercatat.</td></tr>
                ) : (
                  d.riwayat_pembayaran.map((p) => (
                    <tr key={p.pembayaran_id}>
                      <td>{formatTanggal(p.tanggal_bayar)}</td>
                      <td><span className="badge badge-rendah">{p.jenis_pembayaran}</span></td>
                      <td className="num">{formatRupiah(p.jumlah)}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      </div>

      <div className="nota-print-only">
        <div className="nota-sheet">
          <div className="nota-header">
            <div className="nota-brand">
              <div className="nota-monogram" aria-hidden="true">
                <span className="nota-monogram-s">S</span>
                <span className="nota-monogram-m">M</span>
              </div>
              <div className="nota-company">
                <div className="nota-company-name">CV Sekar Melati</div>
                <div className="nota-company-sub">Konveksi, Jahit &amp; Bordir</div>
                <div className="nota-company-sub">Keuangan &amp; Layanan Pesanan</div>
                <div className="nota-company-tagline">
                  Menerima berbagai pesanan konveksi
                  <br />
                  Seragam, jaket, kaos, kemeja, almamater, dll
                </div>
              </div>
            </div>

            <div className="nota-meta-right">
              <div className="nota-dotted-row">Tanggal: {formatTanggalIndo(d.tanggal_masuk)}</div>
              <div className="nota-kepada-label">Kepada</div>
              <div className="nota-dotted-row">Nama : {d.customer.nama_customer}</div>
              <div className="nota-dotted-row">No/Telp : {d.customer.no_kontak || '-'}</div>
            </div>
          </div>

          <div className="nota-number-bar">
            <div className="nota-no-text">NOTA NO. {d.no_pesanan}</div>
            <div className="nota-tenggat-text">Tenggat: {formatTanggalIndo(d.tenggat)}</div>
          </div>

          <table className="nota-table">
            <thead>
              <tr>
                <th style={{ width: '14%' }}>BANYAKNYA</th>
                <th style={{ width: '46%' }}>NAMA BARANG</th>
                <th style={{ width: '20%' }}>HARGA</th>
                <th style={{ width: '20%' }}>JUMLAH</th>
              </tr>
            </thead>
            <tbody>
              {d.items.map((item, idx) => {
                const subtotal = item.subtotal ?? item.kuantitas * item.harga_per_item;
                return (
                  <tr key={item.item_id ?? idx}>
                    <td style={{ textAlign: 'center' }}>{item.kuantitas}</td>
                    <td>{item.rincian_pesanan}</td>
                    <td style={{ textAlign: 'right' }}>{item.harga_per_item.toLocaleString('id-ID')}</td>
                    <td style={{ textAlign: 'right' }}>{subtotal.toLocaleString('id-ID')}</td>
                  </tr>
                );
              })}
              {Array.from({ length: emptyRowCount }).map((_, idx) => (
                <tr key={`empty-${idx}`}>
                  <td>&nbsp;</td>
                  <td>&nbsp;</td>
                  <td>&nbsp;</td>
                  <td>&nbsp;</td>
                </tr>
              ))}
              <tr className="nota-total-row">
                <td colSpan={3} className="nota-total-label">Jumlah Rp.</td>
                <td className="nota-total-value">{d.harga_total.toLocaleString('id-ID')}</td>
              </tr>
            </tbody>
          </table>

          <div className="nota-footer-summary">
            <div>
              <div>Status Pembayaran : {d.status_pesanan}</div>
              <div>Total Dibayar : Rp {d.total_dibayar.toLocaleString('id-ID')}</div>
              <div>Sisa Piutang : Rp {d.sisa_piutang.toLocaleString('id-ID')}</div>
            </div>
            <div className="nota-sign-box">
              <div>Hormat Kami,</div>
              <div className="nota-sign-space" />
              <div>({d.dicatat_oleh})</div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
