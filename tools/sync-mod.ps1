# Mirror the ModKit project's SOURCE files into the repo's mod/ folder.
# The ModKit edits files in C:\Games\...\Mods\ZeroTrace_B5204066; run this before every commit.
#   pwsh tools/sync-mod.ps1            # project -> repo (normal)
#   pwsh tools/sync-mod.ps1 -Restore   # repo -> project (recover the source from git; close the ModKit first)
param([switch]$Restore)

$project = 'C:\Games\inZOIModKit\inZOIModKit\Mods\ZeroTrace_B5204066'
$mirror  = Join-Path (Split-Path $PSScriptRoot -Parent) 'mod'

# Source only: Lua workspace, phone app (ui), data patches + string table, plugin meta and icon.
$dirs  = @('workspace\lua', 'ui', 'Content', 'Meta', 'Resources')
$files = @('ZeroTrace_B5204066.uplugin')

if ($Restore) { $from, $to = $mirror, $project } else { $from, $to = $project, $mirror }
if (-not (Test-Path $from)) { throw "Missing $from" }

foreach ($d in $dirs) {
    $src = Join-Path $from $d
    if (-not (Test-Path $src)) { continue }
    # /MIR keeps the mirror exact (deleted files are removed). Never mirror over the
    # project when restoring: copy only, so nothing in the project gets deleted.
    $mode = if ($Restore) { '/E' } else { '/MIR' }
    robocopy $src (Join-Path $to $d) /NFL /NDL /NJH /NJS /NP $mode | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed for $d ($LASTEXITCODE)" }
}
foreach ($f in $files) {
    $src = Join-Path $from $f
    if (Test-Path $src) {
        New-Item -ItemType Directory -Force $to | Out-Null
        Copy-Item $src (Join-Path $to $f) -Force
    }
}
$global:LASTEXITCODE = 0
Write-Output ("Synced {0} -> {1}" -f $from, $to)
