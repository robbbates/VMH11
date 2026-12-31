# Starts the simulator page with your own files in it. start.cmd runs this: double-click that one.
#
# It looks in the folder VMH11-files, which is beside this repository's folder and not in it, and makes it the first
# time. Every file there, and in the folders and .zip files in it, is written into one script, files.js, which the page
# reads as it opens. A page may not look into a folder by itself, so this does the looking.
#
#   -NoPage    only write files.js, and do not open the page
param([switch]$NoPage)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repository = Split-Path -Parent $PSScriptRoot
$mine = Join-Path (Split-Path -Parent $repository) 'VMH11-files'
if (-not (Test-Path -LiteralPath $mine)) { Write-Host "Made the folder for your files: $mine" }
foreach ($name in 'b8script', 'basic', 'lisp', 'prolog', 'forth', 'pascal', 'cpm', 'flex', 'unix', 'os8', 'apple1', 'kim1', 'zork', 'chip8', 'zx81') {     # (one that a new ROM brought is made later)
    New-Item -ItemType Directory -Force -Path (Join-Path $mine $name) | Out-Null
}

$most = 17MB                                    # a disk of FLEX's is 16 MB at the most, and nothing else is as big
$script:count = 0

function Add-Entry($to, [string]$path, [byte[]]$bytes) {
    $path = $path.Replace('\', '/').Replace('"', '')
    $to.Write('{"path":"' + $path + '","data":"' + [Convert]::ToBase64String($bytes) + "`"},`n")
    $script:count++
}

$to = New-Object System.IO.StreamWriter((Join-Path $mine 'files.js'), $false, (New-Object System.Text.UTF8Encoding($false)))
try {
    $to.Write("// Written by simulator/start.cmd each time it runs. Do not change it: put your files in the folders`nwindow.MY_FILES = [`n")
    foreach ($file in Get-ChildItem -LiteralPath $mine -Recurse -File | Sort-Object FullName) {
        $path = $file.FullName.Substring($mine.Length + 1)
        if ($path -eq 'files.js') { continue }
        if ($file.Extension -eq '.zip') {
            $folder = Split-Path -Parent $path
            $zip = [System.IO.Compression.ZipFile]::OpenRead($file.FullName)
            try {
                foreach ($entry in $zip.Entries) {
                    if (-not $entry.Name -or $entry.Length -gt $most) { continue }      # (a folder has no name)
                    $memory = New-Object System.IO.MemoryStream
                    $from = $entry.Open()
                    $from.CopyTo($memory)
                    $from.Dispose()
                    $inside = $entry.FullName
                    if ($folder) { $inside = "$folder/$inside" }
                    Add-Entry $to $inside $memory.ToArray()
                }
            } finally { $zip.Dispose() }
        }
        elseif ($file.Length -gt $most) { Write-Host "Left out, for it is too big: $path" }
        else { Add-Entry $to $path ([System.IO.File]::ReadAllBytes($file.FullName)) }
    }
    $to.Write("];`n")
} finally { $to.Dispose() }

Write-Host "$script:count of your files are ready, from $mine"
if (-not $NoPage) { Start-Process (Join-Path $PSScriptRoot 'index.html') }
