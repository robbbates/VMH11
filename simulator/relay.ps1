# The relay: the simulator page's way to real BBSs, and to a Linux machine in your house. simulator/start.ps1 starts it, and it runs until its window is closed.
#
# A web page may not open a plain connection, only a WebSocket. So the page opens one to this, and this opens the plain connection and passes the bytes on, both ways.
#
# It is a door into your network, and this is how it stays shut for everybody but the page that start.ps1 opens:
#   - It listens at 127.0.0.1 only. That is this PC itself: no other computer can reach it.
#   - It opens only to a page that knows the word which start.ps1 made up for this start, 32 letters and digits. The word is in files.js, in your folder VMH11-files, and a
#     web site can't read that.
#   - It says no to every page that came from a web site, even with the word. A page that was opened from the disk has no site.
#
# What a page asks for:  ws://127.0.0.1:PORT/WORD/HOST:PORT. If nobody is there, the answer is an error, and no WebSocket.
# RFC 6455 is the WebSocket: a request as on the web, an answer, and then frames. A frame is a byte for its kind, its length, and what is in it. What comes from a page is
# mixed with four bytes of its own, which have to be taken off again.

function New-Word {                             # 16 bytes that nobody can guess
    $bytes = New-Object byte[] 16
    $dice = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $dice.GetBytes($bytes)
    $dice.Dispose()
    return [BitConverter]::ToString($bytes).Replace('-', '').ToLower()
}

function New-Frame([int]$kind, [byte[]]$data, [int]$count) {
    $head = if ($count -lt 126) { [byte[]](($kind -bor 0x80), $count) } else { [byte[]](($kind -bor 0x80), 126, ($count -shr 8), ($count -band 255)) }
    $frame = New-Object byte[] ($head.Length + $count)
    [Array]::Copy($head, $frame, $head.Length)
    [Array]::Copy($data, 0, $frame, $head.Length, $count)
    return , $frame
}

function Write-Text($stream, [string]$text) {
    $bytes = [Text.Encoding]::ASCII.GetBytes($text)
    $stream.Write($bytes, 0, $bytes.Length)
}

function Close-Call($call) {
    foreach ($one in $call.Page, $call.Host) { if ($one) { try { $one.Close() } catch { } } }
    $call.State = 'over'
}

# The page's request has come. Is it one of ours? Then begin to call
function Start-Call($call, [string]$request, [string]$word) {
    $first = ($request -split "`r`n")[0]
    $site = if ($request -match '(?im)^Origin:\s*(\S+)') { $Matches[1] } else { '' }
    $known, $name, $port = '', '', 0
    if ($first -cmatch '^GET /([0-9a-f]{32})/([A-Za-z0-9.\-]+):([0-9]{1,5}) HTTP/1\.1$') { $known, $name, $port = $Matches[1], $Matches[2], [int]$Matches[3] }
    if ($known -cne $word -or $site -match '^https?:' -or $port -gt 65535) {
        Write-Text $call.PageStream "HTTP/1.1 403 Forbidden`r`nConnection: close`r`n`r`n"
        Close-Call $call
        return
    }
    if ($request -notmatch '(?im)^Sec-WebSocket-Key:\s*(\S+)') { Close-Call $call; return }
    $sha = [Security.Cryptography.SHA1]::Create()       # (so says the RFC: the key, these letters, and SHA-1. It is no secret, and only shows that a WebSocket is meant)
    $call.Accept = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($Matches[1] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')))
    $sha.Dispose()
    $call.Name = "${name}:$port"
    Write-Host "Calling $($call.Name)"
    $call.Host = New-Object Net.Sockets.TcpClient
    $call.Trying = $call.Host.ConnectAsync($name, $port)
    $call.Until = [DateTime]::UtcNow.AddSeconds(15)
    $call.State = 'calling'
}

# What the page sent is in $call.Kept. Each whole frame in it goes to the other side
function Send-Frames($call) {
    while ($call.Kept.Count -ge 6) {
        $k = $call.Kept
        $kind = $k[0] -band 15
        $length = $k[1] -band 127
        $at = 2
        if ($length -eq 126) { $length = $k[2] * 256 + $k[3]; $at = 4 }
        if ($length -eq 127 -or -not ($k[1] -band 128)) { Close-Call $call; return }        # (64K at once: the page never does that)
        if ($k.Count -lt $at + 4 + $length) { return }
        $data = New-Object byte[] $length
        for ($i = 0; $i -lt $length; $i++) { $data[$i] = $k[$at + 4 + $i] -bxor $k[$at + ($i -band 3)] }
        $k.RemoveRange(0, $at + 4 + $length)
        if ($kind -eq 8) { Close-Call $call; return }
        if ($kind -eq 9) { $f = New-Frame 10 $data $length; $call.PageStream.Write($f, 0, $f.Length) }
        elseif ($kind -le 2 -and $length) { $call.HostStream.Write($data, 0, $length) }
    }
}

# One look at one call. Says whether there was anything to do
function Step-Call($call, [string]$word, [byte[]]$buffer) {
    if ($call.State -eq 'asked') {
        if ([DateTime]::UtcNow -gt $call.Until) { Close-Call $call; return $false }
        if (-not $call.Page.Available) { return $false }
        $n = $call.PageStream.Read($buffer, 0, $buffer.Length)
        $call.Request += [Text.Encoding]::ASCII.GetString($buffer, 0, $n)
        if ($call.Request.Length -gt 8192) { Close-Call $call }
        elseif ($call.Request.EndsWith("`r`n`r`n")) { Start-Call $call $call.Request $word }
        return $true
    }
    if ($call.State -eq 'calling') {
        if (-not $call.Trying.IsCompleted -and [DateTime]::UtcNow -lt $call.Until) { return $false }
        if ($call.Trying.IsCompleted -and -not $call.Trying.IsFaulted) {
            $call.HostStream = $call.Host.GetStream()
            $call.Host.NoDelay = $true
            $call.State = 'open'
            Write-Text $call.PageStream "HTTP/1.1 101 Switching Protocols`r`nUpgrade: websocket`r`nConnection: Upgrade`r`nSec-WebSocket-Accept: $($call.Accept)`r`n`r`n"
        } else {
            Write-Host "$($call.Name) does not answer"
            Write-Text $call.PageStream "HTTP/1.1 502 Bad Gateway`r`nConnection: close`r`n`r`n"
            Close-Call $call
        }
        return $true
    }
    $did = $false
    if ($call.Page.Available) {
        $n = $call.PageStream.Read($buffer, 0, $buffer.Length)
        $call.Kept.AddRange([byte[]]($buffer[0..($n - 1)]))
        Send-Frames $call
        $did = $true
    } elseif ($call.Page.Client.Poll(0, 'SelectRead')) { Close-Call $call; return $true }      # the page was closed
    if ($call.State -ne 'open') { return $true }
    # To the page: no more than a line of 115,200 baud takes, and some. What is not read here waits at the other side, as it would with a real modem
    if ($call.Host.Available) {
        $now = [DateTime]::UtcNow
        if ($now -gt $call.Next) {
            $n = $call.HostStream.Read($buffer, 0, 1024)
            $f = New-Frame 2 $buffer $n
            $call.PageStream.Write($f, 0, $f.Length)
            $from = if ($call.Next -gt $now.AddMilliseconds(-200)) { $call.Next } else { $now.AddMilliseconds(-200) }
            $call.Next = $from.AddMilliseconds($n / 13)
            $did = $true
        }
    } elseif ($call.Host.Client.Poll(0, 'SelectRead') -and -not $call.Host.Available) {            # they have hung up
        Write-Host "$($call.Name) has ended the call"
        $f = New-Frame 8 ([byte[]](3, 232)) 2
        $call.PageStream.Write($f, 0, $f.Length)
        Close-Call $call
        return $true
    }
    return $did
}

# Goes on until the window is closed
function Invoke-Relay([Net.Sockets.TcpListener]$listener, [string]$word) {
    $calls = New-Object Collections.ArrayList
    $buffer = New-Object byte[] 4096
    while ($true) {
        $did = $false
        while ($listener.Pending()) {
            $page = $listener.AcceptTcpClient()
            $page.NoDelay = $true
            [void]$calls.Add(@{ State = 'asked'; Page = $page; PageStream = $page.GetStream(); Request = ''; Until = [DateTime]::UtcNow.AddSeconds(5); Host = $null; HostStream = $null
                    Trying = $null; Accept = ''; Name = ''; Next = [DateTime]::MinValue; Kept = (New-Object Collections.Generic.List[byte]) })
        }
        foreach ($call in @($calls)) {
            try { if (Step-Call $call $word $buffer) { $did = $true } }
            catch { Close-Call $call }          # one of the two lines broke
            if ($call.State -eq 'over') { $calls.Remove($call) }
        }
        if (-not $did) { Start-Sleep -Milliseconds 5 }
    }
}
