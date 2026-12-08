# dsh-plugin-net-access

[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Gumiho12345/dsh-plugin-net-access?style=social&label=Star)](https://github.com/Gumiho12345/dsh-plugin-net-access/stargazers)
[![Awesome DSH Plugin](https://beancookie.github.io/awesome-dsh-plugin/badge.svg)](https://beancookie.github.io/awesome-dsh-plugin)
[![npm version](https://img.shields.io/npm/v/dsh-plugin-net-access.svg)](https://www.npmjs.com/package/dsh-plugin-net-access)

[简体中文](README.md) | English

On Windows with DeepSeek Harness `0.2.2-rc.5`, this plugin makes LibreSSL-backed `curl.exe` available over HTTPS in **Read only** and **Workspace write**. DSH retains its stock permission choices, default, file-write protections, and approval rules.

## Install

Add `github:xinbai-blank/dsh-plugin-net-access` in the DSH Plugins page and approve its install script, or use the CLI:

```powershell
dsh plugin --profile web add "github:xinbai-blank/dsh-plugin-net-access"
```

If the CLI reports `ERR_PNPM_IGNORED_BUILDS`, set the exact package key under `allowBuilds` in the `pnpm-workspace.yaml` named in the log to `true`, then retry. GitHub package keys include the commit SHA, so an update may need fresh approval. If the lockfile still resolves an older commit, append `#<full commit SHA>` to the repository spec.

Setup checks the engine version, prepares the toolbox, and applies the patch. **Restart DSH after setup.** For a source checkout or manual setup, run `./setup.ps1`. Use `./install.ps1 -Check` for a dry run. To use a custom toolbox, set `DSH_NETACCESS_TOOLBIN` to its absolute path before launching DSH.

Upgrades recognize and replace the previous engine patches using their backups. Historical `net-access` session records are read as `workspace-write`, which preserves their original file permissions. If you added a `net-access` entry to a custom profile by hand, remove that entry from the profile.

## Verify

Run these commands in sessions set to **Read only** and **Workspace write**:

```powershell
(Get-Command curl.exe).Source
curl.exe --version
curl.exe -fsS https://example.com
```

The default path is `%USERPROFILE%\.dsh\netaccess-tools\bin\curl.exe`, and the version output should include `LibreSSL`. Explicitly calling the Windows system curl or using `Invoke-WebRequest` still uses Schannel.

## Uninstall

Run `./uninstall.ps1` to restore the engine files, remove the bundle from DSH, and restart DSH.

## License

MIT. Files under `patches/` come from the `@deepseek-ai/dsh-*` packages (MIT, Copyright (c) 2026 DeepSeek); keep their copyright notice when redistributing.

---

If you find this useful, a ⭐ Star would be appreciated.
