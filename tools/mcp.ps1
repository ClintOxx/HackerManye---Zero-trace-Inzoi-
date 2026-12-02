param([string]$Method = 'tools/list', [string]$ParamsJson = '{}', [string]$Url = 'http://localhost:11213/mcp')
$ErrorActionPreference = 'Stop'
$headers = @{ Accept = 'application/json, text/event-stream' }

function Send-Rpc($body) {
    $r = Invoke-WebRequest -Uri $Url -Method Post -Headers $headers -ContentType 'application/json' -Body ($body | ConvertTo-Json -Depth 20 -Compress) -TimeoutSec 240
    $text = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content }
    if ($text -match '(?m)^data:') { $text = (($text -split "`n") | Where-Object { $_ -like 'data:*' } | ForEach-Object { $_.Substring(5).Trim() }) -join '' }
    [pscustomobject]@{ Headers = $r.Headers; Text = $text }
}

$init = Send-Rpc @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ protocolVersion = '2025-06-18'; capabilities = @{}; clientInfo = @{ name = 'local-client'; version = '1.0' } } }
$sid = $init.Headers['Mcp-Session-Id']
if ($sid) { $headers['Mcp-Session-Id'] = [string]($sid | Select-Object -First 1) }
$null = Send-Rpc @{ jsonrpc = '2.0'; method = 'notifications/initialized' }
if ($Method -eq 'initialize') { $init.Text; return }
(Send-Rpc @{ jsonrpc = '2.0'; id = 2; method = $Method; params = ($ParamsJson | ConvertFrom-Json -AsHashtable) }).Text
