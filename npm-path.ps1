# npm can write warnings to stderr while returning a valid path and exit code 0.
function Get-NpmPath([string[]]$Arguments) {
  $npm = Get-Command npm.cmd -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $npm) { return }

  # Windows PowerShell 5.1 treats redirected native stderr as error records.
  # Keep the caller's Stop preference for everything except this native call.
  $ErrorActionPreference = 'Continue'
  $output = & $npm.Source @Arguments 2>$null
  if ($LASTEXITCODE -ne 0 -or @($output).Count -ne 1) { return }
  $directory = ([string]$output).Trim()
  if ($directory -and (Test-Path -LiteralPath $directory -PathType Container)) { return $directory }
}
