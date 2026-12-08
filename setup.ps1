# dsh-plugin-net-access one-click setup
# 1) engine preflight (delegates to install.ps1)
# 2) download and verify the official curl toolbox from curl.se
# 3) apply the engine patch
# ASCII-only on purpose (PS 5.1 + cmd encoding pitfalls with Chinese text).
param(
    [string]$ToolBin = (Join-Path $env:USERPROFILE '.dsh\netaccess-tools\bin'),
    [string]$CurlVersion = '8.21.0_7',
    [switch]$SkipDownload,
    [string[]]$DshRoots,
    [switch]$PostInstall
)
$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $MyInvocation.MyCommand.Path

$installer = Join-Path $Repo 'install.ps1'
if ($PostInstall -and -not $DshRoots -and $env:DSH_INSTALL_DIR) {
    # Prefer the installation that invoked DSH over unrelated npm cache entries.
    $nested = Join-Path $env:DSH_INSTALL_DIR 'node_modules\@deepseek-ai'
    if (Test-Path -LiteralPath (Join-Path $nested 'dsh-sandbox-policy\lib\index.js')) {
        $DshRoots = @($nested)
    } else {
        $DshRoots = @(Split-Path -Parent $env:DSH_INSTALL_DIR)
    }
}
if ($PostInstall -and $env:DSH_NETACCESS_TOOLBIN) {
    $ToolBin = $env:DSH_NETACCESS_TOOLBIN
    if (-not [IO.Path]::IsPathRooted($ToolBin) -or -not (Test-Path -LiteralPath (Join-Path $ToolBin 'curl.exe') -PathType Leaf)) {
        throw 'DSH_NETACCESS_TOOLBIN must point to an absolute directory that already contains curl.exe.'
    }
    $SkipDownload = $true
}

Write-Host "== [1/3] engine preflight =="
& $installer -DshRoots $DshRoots -Check
if (-not $?) { throw 'Net Access engine preflight failed.' }

if ($SkipDownload) {
    Write-Host "== [2/3] skipped (SkipDownload) =="
} else {
    Write-Host "== [2/3] HTTPS toolbox -> $ToolBin =="
    New-Item -ItemType Directory -Force -Path $ToolBin | Out-Null
    if ((Test-Path (Join-Path $ToolBin 'curl.exe')) -and (Test-Path (Join-Path $ToolBin 'curl-ca-bundle.crt'))) {
        Write-Host "toolbox already present, skipping download."
    } else {
        $work = Join-Path $env:TEMP ("dsh-curl-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force -Path $work | Out-Null
        try {
            # Pin the default archive used by unattended setup.
            $url = "https://curl.se/windows/dl-$CurlVersion/curl-$CurlVersion-win64-mingw.zip"
            Write-Host "downloading $url"

            # --- download (IWR first, python urllib as fallback) ---
            $zip = Join-Path $work 'curl.zip'
            $ok = $false
            try { Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -TimeoutSec 120; $ok = (Test-Path $zip) } catch { $ok = $false }
            if (-not $ok) {
                try {
                    $py = "import urllib.request;urllib.request.urlretrieve('$url','$zip')"
                    & python -c $py 2>$null | Out-Null
                    $ok = (Test-Path $zip)
                } catch { $ok = $false }
            }
            if (-not $ok) { throw "download failed - put curl.exe + curl-ca-bundle.crt into $ToolBin manually" }
            if ($CurlVersion -eq '8.21.0_7' -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne 'e469dcdb219d0eca9236b01c7e4bb34fe04af3d4036d350829178dc60f241ae4') {
                throw 'The curl archive did not match the expected SHA-256.'
            }

            # --- extract and copy curl.exe + curl-ca-bundle.crt ---
            Expand-Archive -Path $zip -DestinationPath (Join-Path $work 'x') -Force
            $curlExe = Get-ChildItem (Join-Path $work 'x') -Recurse -Filter 'curl.exe' -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
            if (-not $curlExe) { throw 'curl.exe not found inside the downloaded archive' }
            # Validate the expected version and TLS backend before installation.
            # 1) version must match the downloaded archive
            $vline = (& $curlExe --version 2>&1 | Select-Object -First 1)
            $ver = [regex]::Match($url, 'curl-([0-9.]+)_[0-9]+-win64-mingw\.zip').Groups[1].Value
            if ($ver -eq '' -or $vline -notmatch ("curl " + [regex]::Escape($ver))) { throw "curl version mismatch - expected $ver, got: $vline" }
            # 2) backend must NOT be Schannel (that is the whole point)
            if ($vline -match 'Schannel') { throw 'downloaded curl uses the Schannel backend - unusable in net-access; expected an OpenSSL/LibreSSL build' }
            $binDir = Split-Path $curlExe
            Copy-Item $curlExe (Join-Path $ToolBin 'curl.exe') -Force
            $ca = Join-Path $binDir 'curl-ca-bundle.crt'
            if (Test-Path $ca) { Copy-Item $ca (Join-Path $ToolBin 'curl-ca-bundle.crt') -Force }
            else { throw 'curl-ca-bundle.crt not found inside the downloaded archive' }
            Write-Host 'toolbox installed.'
        } finally {
            Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Host "== [3/3] engine patch =="
& $installer -DshRoots $DshRoots
if (-not $?) { throw 'Net Access engine patch failed.' }

Write-Host ""
Write-Host 'Restart DSH and select Net Access. The npm bundle loads its preset automatically.'
Write-Host 'From a checkout, launch with: dsh --profile web --patch ./plugin/cordis.patch.yml'
Write-Host 'For a custom toolbox, set DSH_NETACCESS_TOOLBIN before launching DSH.'
