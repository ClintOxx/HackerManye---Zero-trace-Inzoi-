param([string]$Name, [string]$ArgsJson = '{}', [int]$Max = 6000)
$params = @{ name = $Name; arguments = ($ArgsJson | ConvertFrom-Json -AsHashtable) } | ConvertTo-Json -Depth 10 -Compress
$r = & (Join-Path $PSScriptRoot 'mcp.ps1') -Method tools/call -ParamsJson $params | ConvertFrom-Json
$t = [string]($r.result.content.text -join "`n")
"=== $Name $ArgsJson"
if ($t.Length -gt $Max) { $t.Substring(0, $Max) + "`n...[cut, total $($t.Length)]" } else { $t }
