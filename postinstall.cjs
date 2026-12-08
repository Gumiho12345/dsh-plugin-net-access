const { spawnSync } = require('node:child_process');
const path = require('node:path');

if (process.platform === 'win32') {
  const powershell = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32',
    'WindowsPowerShell', 'v1.0', 'powershell.exe');
  const result = spawnSync(powershell, [
    '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'RemoteSigned',
    '-File', path.join(__dirname, 'setup.ps1'), '-PostInstall',
  ], { stdio: 'inherit' });

  if (result.error) console.error(`Net Access setup could not start: ${result.error.message}`);
  process.exitCode = result.status ?? 1;
}
