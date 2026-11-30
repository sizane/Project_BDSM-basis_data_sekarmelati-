import React, { useEffect, useState } from 'react';
import axios from 'axios';
import { useParams } from 'react-router-dom';
import { downloadPdf } from '../../lib/download';
import { api } from '../../services/api';
import type { ApiResponse, PesananDetail } from '../../types/api';

export const DetailPesananPage: React.FC = () => {
  const { id } = useParams<{ id: string }>();
  const [detail, setDetail] = useState<PesananDetail | null>(null);
  const [jumlahBayar, setJumlahBayar] = useState<number>(0);
  const [jenisBayar, setJenisBayar] = useState<'Cicilan' | 'Pelunasan'>('Cicilan');
  const [error, setError] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);
  const [downloadingPdf, setDownloadingPdf] = useState(false);
  const [pdfError, setPdfError] = useState<string | null>(null);

  const loadDetail = async () => {
    try {
      const res = await api.get<ApiResponse<PesananDetail>>(`/pesanan/${id}`);
      setDetail(res.data.data);
    } catch (err) {
      console.error(err);
    }
  };

  useEffect(() => {
    loadDetail();
  }, [id]);

  const handleBayarSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccessMsg(null);

    const todayStr = new Date(Date.now() + 7 * 60 * 60 * 1000).toISOString().split('T')[0];

    try {
      await api.post(`/pesanan/${id}/pembayaran`, {
        tanggal_bayar: todayStr,
        jumlah: jumlahBayar,
        jenis_pembayaran: jenisBayar,
      });

      setSuccessMsg('Pembayaran berhasil dicatat!');
      setJumlahBayar(0);
      loadDetail();
    } catch (err: unknown) {
      if (axios.isAxiosError(err) && err.response) {
        setError(err.response.data.message || 'Gagal mencatat pembayaran');
      }
    }
  };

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

  if (!detail) return <div>Memuat detail pesanan...</div>;

  const minNotaRows = 12;
  const emptyRowCount = Math.max(0, minNotaRows - detail.items.length);

  return (
    <div>
      <div className="no-print">
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '0.75rem' }}>
          <h2>Nota Pesanan: {detail.no_pesanan}</h2>
          <div style={{ display: 'flex', gap: '0.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => window.print()}>
              Cetak Nota
            </button>
            <button type="button" className="btn btn-primary" onClick={handleDownloadPdf} disabled={downloadingPdf}>
              {downloadingPdf ? 'Mengunduh...' : 'Download PDF'}
            </button>
          </div>
        </div>
        {pdfError && <div className="alert alert-error" style={{ marginTop: '0.75rem' }}>{pdfError}</div>}
      
      <div className="grid-3" style={{ marginTop: '1.5rem' }}>
        <div className="card">
          <div className="stat-label">Pelanggan</div>
          <div className="stat-value" style={{ fontSize: '1.1rem' }}>{detail.customer.nama_customer}</div>
          <div style={{ color: 'var(--text-secondary)', fontSize: '0.85rem' }}>No: {detail.customer.no_kontak}</div>
        </div>

        <div className="card">
          <div className="stat-label">Ringkasan Tagihan</div>
          <div>Total: <strong>Rp {detail.harga_total.toLocaleString('id-ID')}</strong></div>
          <div>Dibayar: <strong style={{ color: 'var(--primary)' }}>Rp {detail.total_dibayar.toLocaleString('id-ID')}</strong></div>
          <div>Sisa Piutang: <strong style={{ color: 'var(--danger-text)' }}>Rp {detail.sisa_piutang.toLocaleString('id-ID')}</strong></div>
        </div>

        <div className="card">
          <div className="stat-label">Status & Tenggat</div>
          <div style={{ margin: '0.4rem 0' }}>
            <span className={`badge ${detail.status_pesanan === 'Lunas' ? 'badge-lunas' : 'badge-belum-lunas'}`}>
              {detail.status_pesanan}
            </span>
          </div>
          <div style={{ fontSize: '0.85rem' }}>Tenggat: {detail.tenggat}</div>
        </div>
      </div>

      <div className="card">
        <h3 className="card-title">Rincian Barang / Jahit</h3>
        <table className="data-table">
          <thead>
            <tr>
              <th>Rincian Barang</th>
              <th>Qty</th>
              <th>Harga / Item</th>
              <th>Subtotal</th>
            </tr>
          </thead>
          <tbody>
            {detail.items.map((item, idx) => (
              <tr key={idx}>
                <td>{item.rincian_pesanan}</td>
                <td>{item.kuantitas}</td>
                <td>Rp {item.harga_per_item.toLocaleString('id-ID')}</td>
                <td>Rp {((item.subtotal ?? (item.kuantitas * item.harga_per_item))).toLocaleString('id-ID')}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="grid-3">
        <div className="card" style={{ gridColumn: 'span 2' }}>
          <h3 className="card-title">Riwayat Pembayaran</h3>
          <table className="data-table">
            <thead>
              <tr>
                <th>Tanggal</th>
                <th>Jenis</th>
                <th>Nominal</th>
              </tr>
            </thead>
            <tbody>
              {detail.riwayat_pembayaran.map((p) => (
                <tr key={p.pembayaran_id}>
                  <td>{p.tanggal_bayar}</td>
                  <td><span className="badge badge-rendah">{p.jenis_pembayaran}</span></td>
                  <td>Rp {p.jumlah.toLocaleString('id-ID')}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {detail.status_pesanan === 'Belum Lunas' && (
          <div className="card">
            <h3 className="card-title">Catat Pembayaran</h3>
            {error && <div className="alert alert-error">{error}</div>}
            {successMsg && <div className="alert" style={{ background: 'var(--status-lunas-bg)', color: 'var(--status-lunas-text)' }}>{successMsg}</div>}

            <form onSubmit={handleBayarSubmit}>
              <div className="form-group">
                <label className="form-label">Jenis Pembayaran</label>
                <select className="form-select" value={jenisBayar} onChange={(e) => setJenisBayar(e.target.value as 'Cicilan' | 'Pelunasan')}>
                  <option value="Cicilan">Cicilan</option>
                  <option value="Pelunasan">Pelunasan</option>
                </select>
              </div>

              <div className="form-group">
                <label className="form-label">Nominal Pembayaran (Rp)</label>
                <input
                  type="number"
                  className="form-input"
                  value={jumlahBayar}
                  max={detail.sisa_piutang}
                  onChange={(e) => setJumlahBayar(Number(e.target.value))}
                  required
                />
              </div>

              <button type="submit" className="btn btn-primary" style={{ width: '100%' }}>
                Simpan Pembayaran
              </button>
            </form>
          </div>
        )}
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
              <div className="nota-dotted-row">Tanggal: {detail.tanggal_masuk}</div>
              <div className="nota-kepada-label">Kepada</div>
              <div className="nota-dotted-row">{detail.customer.nama_customer}</div>
              <div className="nota-dotted-row">{detail.customer.no_kontak || '-'}</div>
            </div>
          </div>

          <div className="nota-number-bar">
            <div className="nota-no-text">NOTA NO. {detail.no_pesanan}</div>
            <div className="nota-tenggat-text">Tenggat: {detail.tenggat}</div>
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
              {detail.items.map((item, idx) => {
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
                <td className="nota-total-value">{detail.harga_total.toLocaleString('id-ID')}</td>
              </tr>
            </tbody>
          </table>

          <div className="nota-footer-summary">
            <div>
              <div>Status Pembayaran : {detail.status_pesanan}</div>
              <div>Total Dibayar : Rp {detail.total_dibayar.toLocaleString('id-ID')}</div>
              <div>Sisa Piutang : Rp {detail.sisa_piutang.toLocaleString('id-ID')}</div>
            </div>
            <div className="nota-sign-box">
              <div>Hormat Kami,</div>
              <div className="nota-sign-space" />
              <div>({detail.dicatat_oleh})</div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};