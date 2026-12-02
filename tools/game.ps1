param([string]$Name, [string]$ArgsJson = '{}', [int]$Max = 3000)
$params = @{ name = $Name; arguments = ($ArgsJson | ConvertFrom-Json -AsHashtable) } | ConvertTo-Json -Depth 10 -Compress
$r = & (Join-Path $PSScriptRoot 'mcp.ps1') -Method tools/call -ParamsJson $params -Url 'http://127.0.0.1:11212/mcp' | ConvertFrom-Json
$t = if ($r.error) { "RPC error: $($r.error.message)" } else { [string]($r.result.content.text -join "`n") }
"=== $Name $ArgsJson"
if ($t.Length -gt $Max) { $t.Substring(0, $Max) + "`n...[cut, total $($t.Length)]" } else { $t }
