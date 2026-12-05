#!/usr/bin/env bash
set -euo pipefail

# Full backup & verifikasi database sekar_melati_db untuk deploy di Linux / VPS.
# Penggunaan:
#   DB_SERVER="localhost" DB_USER="sa" DB_PASSWORD="***" ./backup_sekar_melati.sh

DB_SERVER="${DB_SERVER:-localhost}"
DB_NAME="${DB_NAME:-sekar_melati_db}"
DB_USER="${DB_USER:-sa}"
DB_PASSWORD="${DB_PASSWORD:?Environment variable DB_PASSWORD wajib diisi}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/sekar_melati}"
KEEP_COUNT="${KEEP_COUNT:-6}"
SQLCMD_BIN="${SQLCMD_BIN:-sqlcmd}"

mkdir -p "$BACKUP_DIR"

TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BASE_NAME="${DB_NAME}_${TIMESTAMP}"
BAK_PATH="${BACKUP_DIR}/${BASE_NAME}.bak"
GZ_PATH="${BAK_PATH}.gz"
LOG_PATH="${BACKUP_DIR}/backup.log"

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_PATH"
}

log "Memulai full backup database '${DB_NAME}' di server '${DB_SERVER}'..."

"$SQLCMD_BIN" -S "$DB_SERVER" -U "$DB_USER" -P "$DB_PASSWORD" -C -b -Q "
BACKUP DATABASE [${DB_NAME}]
TO DISK = N'${BAK_PATH}'
WITH INIT, CHECKSUM, STATS = 10;

RESTORE VERIFYONLY
FROM DISK = N'${BAK_PATH}'
WITH CHECKSUM;
"

if [[ ! -f "$BAK_PATH" ]]; then
  log "ERROR: File backup tidak ditemukan di ${BAK_PATH}. Pastikan user mssql memiliki izin tulis."
  exit 1
fi

log "Mengompresi backup ke ${GZ_PATH}..."
gzip -f "$BAK_PATH"

SIZE_HUMAN="$(du -h "$GZ_PATH" | cut -f1)"
log "Backup & verifikasi berhasil: ${GZ_PATH} (${SIZE_HUMAN})"

# Rotasi backup lama: simpan maksimal KEEP_COUNT file terbaru
mapfile -t OLD_FILES < <(ls -1t "${BACKUP_DIR}/${DB_NAME}_"*.bak.gz 2>/dev/null | tail -n +"$((KEEP_COUNT + 1))" || true)
for file in "${OLD_FILES[@]}"; do
  rm -f "$file"
  log "Menghapus backup lama (rotasi): $(basename "$file")"
done

log "Proses backup selesai."
