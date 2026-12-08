# dsh-plugin-net-access uninstaller
# Restores the engine files backed up by the current installer.
param(
  [string[]]$DshRoots
)
$ErrorActionPreference = 'Continue'
$Repo = Split-Path -Parent $MyInvocation.MyCommand.Path
$Manifest = [System.IO.File]::ReadAllText((Join-Path $Repo 'manifest.json'), [System.Text.Encoding]::UTF8) | ConvertFrom-Json

function Get-DshRoots {
  $roots = @()
  $npmCache = $null
  try { $npmCache = (npm config get cache 2>$null).Trim() } catch {}
  $candidates = @()
  $npxDirs = @()
  if ($npmCache) { $npxDirs += (Join-Path $npmCache '_npx') }
  $npxDirs += (Join-Path $env:LOCALAPPDATA 'npm-cache\_npx')
  $npxDirs += (Join-Path $env:USERPROFILE '.npm\_npx')
  foreach ($npx in $npxDirs) {
    if (-not (Test-Path $npx)) { continue }
    # npm's npx cache layout is _npx\<hash>\node_modules\@deepseek-ai, so
    # every hash subdirectory is a candidate root (the _npx dir itself is
    # kept for older flat layouts).
    $candidates += $npx
    Get-ChildItem $npx -Directory -ErrorAction SilentlyContinue | ForEach-Object {
      $candidates += (Join-Path $_.FullName 'node_modules')
    }
  }
  $candidates += (Join-Path $env:USERPROFILE '.dsh\profiles\node_modules')
  $candidates += (Join-Path $env:USERPROFILE '.dsh\profiles\web\node_modules')
  foreach ($c in $candidates) {
    if (-not (Test-Path $c)) { continue }
    $roots += (Join-Path $c '@deepseek-ai')
  }
  try {
    $g = npm root -g 2>$null
    if ($g -and (Test-Path (Join-Path $g '@deepseek-ai'))) { $roots += (Join-Path $g '@deepseek-ai') }
  } catch {}
  if ($env:DSH_INSTALL_DIR) { $roots += (Join-Path $env:DSH_INSTALL_DIR 'node_modules\@deepseek-ai') }
  foreach ($root in @($roots)) {
    $roots += (Join-Path $root 'dsh\node_modules\@deepseek-ai')
  }
  $roots | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Sort-Object -Unique
}

$roots = @()
if ($DshRoots -and $DshRoots.Count -gt 0) { $roots = $DshRoots } else { $roots = @(Get-DshRoots) }
$restored = 0
foreach ($root in $roots) {
  foreach ($entry in $Manifest.recipes) {
    $bak = Join-Path $root ($entry.file + '.netaccess.bak')
    if (Test-Path $bak) {
      Copy-Item $bak (Join-Path $root $entry.file) -Force
      Remove-Item $bak -Force
      $restored++
      Write-Host "RESTORED: $($entry.file)"
    }
  }
}

Write-Host "Uninstall done: $restored engine files restored. Remove the bundle or --patch argument and restart DSH."
