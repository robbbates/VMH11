# Starts the simulator page with your own files in it. start.cmd runs this: double-click that one.
#
# It looks in the folder VMH11-files, which is beside this repository's folder and not in it, and makes it the first
# time. Every file there, and in the folders and .zip files in it, is written into one script, files.js, which the page
# reads as it opens. A page may not look into a folder by itself, so this does the looking.
#
# Then it stays, for the page's terminal (ROM bank 29) can call real BBSs by way of this window: relay.ps1 says how, and who else can't.
#
#   -NoPage    only write files.js, and do not open the page
#   -NoRelay   open the page, and do not stay
#   -OnlyRelay do not open the page, but stay (tools/test_relay.js wants that)
param([switch]$NoPage, [switch]$NoRelay, [switch]$OnlyRelay)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repository = Split-Path -Parent $PSScriptRoot
$mine = Join-Path (Split-Path -Parent $repository) 'VMH11-files'
if (-not (Test-Path -LiteralPath $mine)) { Write-Host "Made the folder for your files: $mine" }
foreach ($name in 'b8script', 'basic', 'lisp', 'prolog', 'forth', 'pascal', 'cpm', 'flex', 'unix', 'os8', 'apple1', 'kim1', 'pet', 'cpm65', 'zork', 'chip8', 'zx81', 'smalltalk', 'elf') {     # (one that a new ROM brought is made later)
    New-Item -ItemType Directory -Force -Path (Join-Path $mine $name) | Out-Null
}

# The relay: a number for its door that is free, and the word for this start
. (Join-Path $PSScriptRoot 'relay.ps1')
$listener = $null
if (-not $NoPage -and -not $NoRelay) {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $word = New-Word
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
    if ($listener) { $to.Write("window.RELAY = {port: $($listener.LocalEndpoint.Port), word: '$word'};`n") }
} finally { $to.Dispose() }

Write-Host "$script:count of your files are ready, from $mine"
if (-not $NoPage -and -not $OnlyRelay) { Start-Process (Join-Path $PSScriptRoot 'index.html') }
if ($listener) {
    Write-Host 'The terminal in ROM bank 29 can call real BBSs as long as this window is open. Everything else works without it, so you may close it.'
    try { Invoke-Relay $listener $word } finally { $listener.Stop() }
}
