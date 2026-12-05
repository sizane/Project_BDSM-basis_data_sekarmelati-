# Panduan Backup Berkala (2–3 Bulan Sekali) — Sekar Melati

Skrip di folder ini melakukan **Full Database Backup (`.bak`)** terhadap `sekar_melati_db`, sehingga seluruh data dan objek database ikut tersimpan utuh:
- **Nota & Pesanan**: `pesanan`, `item_pesanan`
- **Piutang & Pembayaran**: `customers`, `pembayaran`, `level_utang`
- **Pengeluaran**: `pengeluaran`
- **History Audit & Akses**: `audit_logs`, `admins`, `revoked_tokens`
- **Objek Database**: seluruh *views*, *functions*, *stored procedures*, dan *triggers*.

Setiap proses backup otomatis menjalankan:
1. `BACKUP DATABASE ... WITH INIT, CHECKSUM`
2. `RESTORE VERIFYONLY ... WITH CHECKSUM` (memastikan file backup tidak korup)
3. Kompresi ke `.zip` (Windows) atau `.bak.gz` (Linux) agar hemat ruang penyimpanan
4. Rotasi otomatis (default menyimpan **6 file backup terakhir**).

---

## A. Deploy di Windows Server (Task Scheduler)

### 1. Siapkan Folder & Izin Akses SQL Server
SQL Server service harus memiliki izin tulis ke folder backup (misalnya `C:\Backups\sekar_melati`).
- Jika memakai SQL Server default: beri izin **Modify** ke akun `NT SERVICE\MSSQLSERVER`.
- Jika memakai SQL Server Express: beri izin **Modify** ke akun `NT SERVICE\MSSQL$SQLEXPRESS`.

### 2. Uji Jalankan Manual
Buka PowerShell sebagai Administrator:
```powershell
# Menggunakan Windows Authentication (lokal)
.\database\backup\backup_sekar_melati.ps1 -Server "localhost" -BackupDir "C:\Backups\sekar_melati"

# Atau menggunakan SQL Server Authentication
.\database\backup\backup_sekar_melati.ps1 -Server "localhost" -Username "sa" -Password "PasswordAnda" -BackupDir "C:\Backups\sekar_melati"
```
Pastikan muncul file `.zip` dan catatan sukses di `C:\Backups\sekar_melati\backup.log`.

### 3. Jadwalkan di Windows Task Scheduler (Setiap 2 atau 3 Bulan)
1. Buka **Task Scheduler** → **Create Task...**
2. Tab **General**:
   - Name: `Backup DB Sekar Melati`
   - Pilih **Run whether user is logged on or not** dan centang **Run with highest privileges**.
3. Tab **Triggers** → **New...**:
   - Begin the task: **On a schedule**
   - Pilih **Monthly**
   - **Months**:
     - Untuk **2 bulan sekali**: centang `January, March, May, July, September, November` (atau bulan genap).
     - Untuk **3 bulan sekali (kuartal)**: centang `January, April, July, October`.
   - **Days**: pilih `1` (tanggal 1 setiap bulan terpilih), jam `02:00:00`.
4. Tab **Actions** → **New...**:
   - Action: **Start a program**
   - Program/script: `powershell.exe`
   - Add arguments:
     ```text
     -NoProfile -ExecutionPolicy Bypass -File "C:\path\ke\repo\database\backup\backup_sekar_melati.ps1" -Server "localhost" -BackupDir "C:\Backups\sekar_melati"
     ```

---

## B. Deploy di Linux / VPS (Cron)

1. Beri izin eksekusi dan pastikan user `mssql` bisa menulis ke folder backup:
   ```bash
   sudo mkdir -p /var/backups/sekar_melati
   sudo chown mssql:mssql /var/backups/sekar_melati
   chmod +x database/backup/backup_sekar_melati.sh
   ```
2. Uji manual:
   ```bash
   DB_SERVER="localhost" DB_USER="sa" DB_PASSWORD="PasswordAnda" ./database/backup/backup_sekar_melati.sh
   ```
3. Tambahkan ke `crontab -e`:
   - **Setiap 2 bulan sekali** (tanggal 1 jam 02:00):
     ```cron
     0 2 1 */2 * DB_SERVER="localhost" DB_USER="sa" DB_PASSWORD="PasswordAnda" /path/ke/repo/database/backup/backup_sekar_melati.sh
     ```
   - **Setiap 3 bulan sekali** (tanggal 1 jam 02:00):
     ```cron
     0 2 1 */3 * DB_SERVER="localhost" DB_USER="sa" DB_PASSWORD="PasswordAnda" /path/ke/repo/database/backup/backup_sekar_melati.sh
     ```

---

## C. Cara Restore Database

1. Ekstrak file `.zip` (atau `gunzip` di Linux) untuk mendapatkan file `.bak`.
2. Jalankan perintah berikut di SSMS atau `sqlcmd`:
   ```sql
   USE master;
   GO
   ALTER DATABASE sekar_melati_db SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   GO
   RESTORE DATABASE sekar_melati_db
   FROM DISK = N'C:\Backups\sekar_melati\sekar_melati_db_YYYYMMDD_HHMMSS.bak'
   WITH REPLACE, RECOVERY;
   GO
   ALTER DATABASE sekar_melati_db SET MULTI_USER;
   GO
   ```

---

## D. Catatan Keamanan Deploy
- **Off-site Backup**: Karena interval backup 2–3 bulan sekali, sangat disarankan menyinkronkan folder `C:\Backups\sekar_melati` (atau `/var/backups/sekar_melati`) ke penyimpanan terpisah seperti Google Drive, OneDrive, atau AWS S3 (`rclone`) agar data tetap aman jika server/disk utama rusak.
- **Jangan simpan kredensial di Git**: Jika memakai SQL Authentication di Task Scheduler/cron, gunakan akun khusus backup (`db_backupoperator`) atau Windows Authentication.
