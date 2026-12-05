<#
.SYNOPSIS
    Full backup & verifikasi database sekar_melati_db untuk kebutuhan deploy (Windows).
.DESCRIPTION
    Membuat full backup (.bak) yang mencakup seluruh tabel (pesanan/nota, item_pesanan,
    pengeluaran, customers, pembayaran/piutang, level_utang, audit_logs, admins, dll.)
    beserta views, functions, stored procedures, dan triggers.
    Setelah backup selesai, skrip melakukan RESTORE VERIFYONLY, kompresi ke .zip,
    dan rotasi file backup lama.
#>

[CmdletBinding()]
param(
    [string]$Server = "localhost",
    [string]$Database = "sekar_melati_db",
    [string]$BackupDir = "C:\Backups\sekar_melati",
    [string]$Username = "",
    [string]$Password = "",
    [int]$KeepCount = 6,
    [bool]$CompressToZip = $true,
    [bool]$TrustServerCertificate = $true
)

$ErrorActionPreference = "Stop"

# Pastikan folder backup tersedia
if (-not (Test-Path -Path $BackupDir)) {
    New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$BaseName = "${Database}_${Timestamp}"
$BakPath = Join-Path $BackupDir "${BaseName}.bak"
$ZipPath = Join-Path $BackupDir "${BaseName}.zip"
$LogPath = Join-Path $BackupDir "backup.log"

function Write-Log {
    param([string]$Message)
    $Line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $Line
    Add-Content -Path $LogPath -Value $Line
}

try {
    Write-Log "Memulai full backup database '$Database' di server '$Server'..."

    $EscapedBakPath = $BakPath.Replace("'", "''")
    $EscapedDb = $Database.Replace("]", "]]")

    $SqlQuery = @"
BACKUP DATABASE [$EscapedDb]
TO DISK = N'$EscapedBakPath'
WITH INIT, CHECKSUM, STATS = 10;

RESTORE VERIFYONLY
FROM DISK = N'$EscapedBakPath'
WITH CHECKSUM;
"@

    $SqlCmdArgs = @("-S", $Server, "-b", "-Q", $SqlQuery)
    if ($TrustServerCertificate) {
        $SqlCmdArgs += "-C"
    }
    if (-not [string]::IsNullOrWhiteSpace($Username)) {
        $SqlCmdArgs += @("-U", $Username, "-P", $Password)
    }
    else {
        $SqlCmdArgs += "-E"
    }

    & sqlcmd @SqlCmdArgs
    if ($LASTEXITCODE -ne 0) {
        throw "sqlcmd gagal dengan exit code $LASTEXITCODE"
    }

    if (-not (Test-Path -Path $BakPath)) {
        throw "File backup tidak ditemukan di $BakPath. Pastikan service SQL Server memiliki izin tulis ke folder tersebut."
    }

    $FinalFile = $BakPath
    if ($CompressToZip) {
        Write-Log "Mengompresi backup ke $ZipPath..."
        Compress-Archive -Path $BakPath -DestinationPath $ZipPath -CompressionLevel Optimal -Force
        Remove-Item -Path $BakPath -Force
        $FinalFile = $ZipPath
    }

    $SizeMB = [math]::Round((Get-Item $FinalFile).Length / 1MB, 2)
    Write-Log "Backup & verifikasi berhasil: $FinalFile ($SizeMB MB)"

    # Rotasi backup lama: simpan maksimal $KeepCount file terbaru
    $Pattern = if ($CompressToZip) { "${Database}_*.zip" } else { "${Database}_*.bak" }
    $OldBackups = Get-ChildItem -Path $BackupDir -Filter $Pattern |
        Sort-Object LastWriteTime -Descending |
        Select-Object -Skip $KeepCount

    foreach ($OldFile in $OldBackups) {
        Remove-Item -Path $OldFile.FullName -Force
        Write-Log "Menghapus backup lama (rotasi): $($OldFile.Name)"
    }

    Write-Log "Proses backup selesai."
    exit 0
}
catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    exit 1
}
