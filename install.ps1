# dsh-plugin-net-access installer (version-checked structural recipes for Windows)
# Each recipe checks exact anchors before writing any engine file.
# Original files are backed up as *.netaccess.bak. The installer does not
# edit profiles. Use -Check to validate the selected installation without writes.
param(
  [string[]]$DshRoots,
  [switch]$Check
)
if ($env:OS -ne 'Windows_NT') { throw 'Net Access requires Windows.' }
$ErrorActionPreference = 'Stop'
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

function Read-Text($path) {
  try { return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) }
  catch { return $null }
}
function Write-Text($path, $text) {
  $enc = New-Object System.Text.UTF8Encoding($false)   # no BOM, byte-true
  [System.IO.File]::WriteAllText($path, $text, $enc)
}
function Test-Markers($text, $markers) {
  foreach ($m in $markers) { if (-not $text.Contains($m)) { return $false } }
  return $true
}
function Find-LineBlock($text, $block) {
  $lines = @($text -split "`n")
  $hits = @()
  for ($i = 0; $i -le $lines.Count - $block.Count; $i++) {
    $match = $true
    for ($k = 0; $k -lt $block.Count; $k++) {
      if ($lines[$i + $k] -ne $block[$k]) { $match = $false; break }
    }
    if ($match) { $hits += $i }
  }
  if ($hits.Count -eq 0) { return -1 }
  if ($hits.Count -gt 1) { return -2 }
  return $hits[0]
}
function Shorten($s) {
  if ($null -eq $s) { return '' }
  $s = $s.Replace("`n", ' / ')
  if ($s.Length -gt 70) { $s = $s.Substring(0, 70) + '...' }
  return $s
}
function Apply-Recipe($text, $steps) {
  # Throws on the first missing/ambiguous anchor; returns the patched text.
  $lines = [System.Collections.Generic.List[string]]::new()
  $lines.AddRange([string[]]@($text -split "`n"))
  foreach ($step in $steps) {
    if ($step.type -eq 'insert') {
      $anchor = [string[]]@($step.before -split "`n")
      $idx = Find-LineBlock ([string]::Join("`n", $lines.ToArray())) $anchor
      if ($idx -lt 0) { throw "insert anchor missing: $(Shorten $step.before)" }
      $ins = [string[]]@($step.lines -split "`n")
      $lines.InsertRange($idx, $ins)
    } elseif ($step.type -eq 'replace') {
      $frm = [string[]]@($step.from -split "`n")
      $idx = Find-LineBlock ([string]::Join("`n", $lines.ToArray())) $frm
      if ($idx -lt 0) { throw "replace target missing: $(Shorten $step.from)" }
      $to = [string[]]@($step.to -split "`n")
      $lines.RemoveRange($idx, $frm.Count)
      $lines.InsertRange($idx, $to)
    } else {
      throw "unknown recipe step type: $($step.type)"
    }
  }
  return [string]::Join("`n", $lines.ToArray())
}

# ---- Phase 1: plan (no writes) ----
$roots = @()
if ($DshRoots -and $DshRoots.Count -gt 0) {
  $roots = @($DshRoots | Where-Object { Test-Path $_ })
  if ($roots.Count -eq 0) { Write-Host "ABORT: none of the given -DshRoots exist."; exit 1 }
} else {
  $roots = @(Get-DshRoots)
}
if ($roots.Count -eq 0) {
  Write-Host "ABORT: no DSH installation found (scanned npm caches, ~/.dsh/profiles and npm global)."
  Write-Host "Install DeepSeek Harness first (npx @deepseek-ai/dsh web), then re-run this script."
  exit 1
}
$blockers = @()
$plan = @()
$matched = 0
foreach ($root in $roots) {
  $root = (Resolve-Path -LiteralPath $root).ProviderPath
  $cli = Join-Path $root 'dsh\package.json'
  if (-not (Test-Path -LiteralPath $cli)) {
    $cli = Join-Path $root '..\..\package.json'
  }
  $metadata = Read-Text $cli | ConvertFrom-Json
  if ($metadata.name -ne '@deepseek-ai/dsh' -or $metadata.version -ne $Manifest.dshVersion) {
    if ($DshRoots) { $blockers += "  $root is not a DSH $($Manifest.dshVersion) installation" }
    continue
  }
  if (-not $DshRoots -and -not (Test-Path -LiteralPath (Join-Path $root $Manifest.recipes[0].file))) { continue }
  $matched++
  Write-Host "== install root: $root"
  foreach ($recipe in @($Manifest.recipes)) {
    $target = Join-Path $root $recipe.file
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
      $blockers += "  missing file: $target"
      continue
    }
    $text = Read-Text $target
    if ($null -eq $text) { $blockers += "  cannot read: $target"; continue }
    $wasCrlf = $text.Contains("`r`n")
    $text = $text.Replace("`r`n", "`n")
    if (Test-Markers $text $recipe.markers) {
      Write-Host "ALREADY PATCHED: $($recipe.file)"; continue
    }
    try {
      $patched = Apply-Recipe $text $recipe.steps
      if (-not (Test-Markers $patched $recipe.markers)) {
        throw "markers missing after patch ($($recipe.markers -join ', '))"
      }
    } catch {
      $blockers += "  $target`n    $($_.Exception.Message)"
      continue
    }
    $bak = "$target.netaccess.bak"
    if ((Test-Path -LiteralPath $bak) -and ((Read-Text $bak) -cne (Read-Text $target))) {
      $blockers += "  stale backup: $bak (move it aside before patching this DSH version)"
      continue
    }
    if ($wasCrlf) { $patched = $patched.Replace("`n", "`r`n") }
    $plan += @{ recipe = $recipe; target = $target; patched = $patched }
  }
}
if ($matched -eq 0) { $blockers += "  no complete DSH $($Manifest.dshVersion) installation selected" }
if ($blockers.Count -gt 0) {
  Write-Host "ABORT: recipe anchors were not found - the installed DSH structure differs from what the plugin expects, or files were modified by something else. Nothing was changed. Update the plugin or report this:"
  $blockers | ForEach-Object { Write-Host $_ }
  exit 1
}

if ($Check) {
  Write-Host "Check passed: $($plan.Count) file(s) to patch. Nothing was changed."
  return
}

# ---- Phase 2: apply ----
if ($plan.Count -eq 0) {
  Write-Host 'Nothing to do (all targets already patched or absent).'
} else {
  foreach ($item in $plan) {
    $bak = "$($item.target).netaccess.bak"
    if (-not (Test-Path $bak)) { Copy-Item $item.target $bak -Force; Write-Host "  backup: $($item.recipe.file).netaccess.bak" }
    Write-Text $item.target $item.patched
    Write-Host "  PATCHED: $($item.recipe.file)"
  }
}

Write-Host 'Engine patch ready. Load the bundle in DSH or start with --patch plugin/cordis.patch.yml (see README.md).'