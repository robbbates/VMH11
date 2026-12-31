# Fetches the disk of MINI-UNIX, for ROM bank 14, the PDP-11. get-unix.cmd runs this: double-click that one.
#
# Unix is not in this repository. The Unix Heritage Society has it in its archive, and this saves it from there to your own
# folder VMH11-files\unix, which is beside this repository's folder and not in it. Then it starts the simulator, as start.cmd does.
#
#   -Yes       do not ask first
#   -NoPage    do not open the page
#   -From      another address to fetch it from
param([switch]$Yes, [switch]$NoPage, [string]$From = 'https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape1.bin.gz')
$ErrorActionPreference = 'Stop'

$folder = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'VMH11-files'
$folder = Join-Path $folder 'unix'
$disk = Join-Path $folder 'tape1.bin.gz'
$part = "$disk.part"

function Test-Disk([string]$path) {             # whole, and a disk's size? A .gz ends with the size of what is in it
    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -lt 100000 -or $bytes[0] -ne 0x1F -or $bytes[1] -ne 0x8B) { return $false }
    $says = [System.BitConverter]::ToUInt32($bytes, $bytes.Length - 4)
    $from = New-Object System.IO.Compression.GZipStream((New-Object System.IO.MemoryStream(,$bytes)), [System.IO.Compression.CompressionMode]::Decompress)
    $to = New-Object System.IO.MemoryStream
    try { $from.CopyTo($to) } catch { return $false } finally { $from.Dispose() }
    return ($to.Length -eq $says -and $says -le 4872 * 512)         # an RK05 has 4,872 blocks
}

if ((Test-Path -LiteralPath $disk) -or (Test-Path -LiteralPath (Join-Path $folder 'tape1.bin'))) {
    Write-Host "Unix's disk is there already, in $folder"
}
else {
    Write-Host 'This fetches MINI-UNIX, the Unix of 1975 for small PDP-11s: one disk, 817K.'
    Write-Host "  From  $From"
    Write-Host "  To    $disk"
    Write-Host 'It comes from the archive of the Unix Heritage Society, and is no part of VMH11.'
    if (-not $Yes -and (Read-Host 'Fetch it? (y/n)') -notmatch '^\s*y') { Write-Host 'Nothing was fetched.'; exit 0 }
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    $wrong = $null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12     # (an older Windows does not offer it by itself)
        (New-Object System.Net.WebClient).DownloadFile($From, $part)
        if (-not (Test-Disk $part)) { $wrong = 'What came is not the whole disk.' }
    } catch { $wrong = $_.Exception.GetBaseException().Message }
    if ($wrong) {
        if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part }
        Write-Host ''
        Write-Host "That did not work: $wrong"
        Write-Host 'By hand:'
        Write-Host "  1. Open this in your browser, and it saves the file:  $From"
        Write-Host "  2. Put the file in this folder:  $folder"
        Write-Host '  3. Double-click start.cmd'
        exit 1
    }
    Move-Item -LiteralPath $part -Destination $disk
    Write-Host 'The disk is there.'
}
Write-Host 'On the page: choose ROM bank 14, the PDP-11/40, and pick "Start Unix, and log in" from the list.'
& (Join-Path $PSScriptRoot 'start.ps1') -NoPage:$NoPage
