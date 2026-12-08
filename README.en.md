# dsh-plugin-net-access

[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Gumiho12345/dsh-plugin-net-access?style=social&label=Star)](https://github.com/Gumiho12345/dsh-plugin-net-access/stargazers)
[![Awesome DSH Plugin](https://beancookie.github.io/awesome-dsh-plugin/badge.svg)](https://beancookie.github.io/awesome-dsh-plugin)
[![npm version](https://img.shields.io/npm/v/dsh-plugin-net-access.svg)](https://www.npmjs.com/package/dsh-plugin-net-access)

[简体中文](README.md) | English

A permission-mode patch for DSH: adds a **Net Access** mode that keeps the workspace-write file protection while restoring HTTPS inside the sandbox.

DSH's Windows sandbox (workspace-write) blocks Schannel-based HTTPS requests (error `0x8009030E`), so the built-in curl and Invoke-WebRequest don't work inside it. Net Access keeps the exact same file-write protection as workspace-write and makes HTTPS work again in the sandbox. This branch supports DSH `0.2.2-rc.5` on Windows.

## What it does

- `curl.exe` works with HTTPS inside the sandbox
- File-write protection identical to workspace-write: writes outside the workspace are denied
- A new **Net Access** option in the permission selector
- python / node HTTPS is unaffected

## How it works

The sandbox token stays exactly the same as workspace-write; the runner just prepends an OpenSSL-based curl to PATH so HTTPS no longer goes through the blocked Schannel. Full technical write-up: [docs/findings-zh.md](docs/findings-zh.md).

## Install

Add `github:xinbai-blank/dsh-plugin-net-access` from the DSH Plugins page and allow the package's install script when prompted. You can also install from the CLI:

```powershell
dsh plugin --profile web add "github:xinbai-blank/dsh-plugin-net-access"
```

If the CLI reports `ERR_PNPM_IGNORED_BUILDS`, set the exact package key under `allowBuilds` in the `pnpm-workspace.yaml` named in the log to `true`, then retry. The key for a GitHub install includes the commit SHA and may need fresh approval after an update.

Starting with `0.3.1`, the approved `postinstall` prepares the toolbox and patches the local DSH engine. Restart DSH to select **Net Access**. If install scripts are disabled, run `setup.ps1` from the installed package manually.

If you downloaded the source from GitHub, run:

```powershell
.\setup.ps1
```

`setup.ps1` checks the DSH version and structural anchors, backs up and patches the engine files, then downloads a non-Schannel curl build into `%USERPROFILE%\.dsh\netaccess-tools\bin\`. Run `install.ps1 -Check` for a dry run. Use `-DshRoots` to select the engine's `node_modules\@deepseek-ai` directory. If you already have a toolbox, use `-SkipDownload` and set `DSH_NETACCESS_TOOLBIN` to its absolute path before starting DSH.

**Restart DSH after setup.** With the npm bundle installed, start Web as usual. To use the checkout directly, run `dsh --profile web --patch ./plugin/cordis.patch.yml` from the repository. On Windows Web profiles with the standard `workspace-write` default, fresh sessions use **Net Access** across Standard, PTC, Minimal, Creator, and custom agent presets that share the Host permission service. Existing sessions keep their permissions. Other explicit deployment modes and saved user defaults still take precedence. Use `/permission net-access` to switch a session manually.

The bundle or the `--patch` argument loads the preset. If your web profile already overrides the `permission` row, merge the `net-access` entry into your preset table. Use the corresponding plugin patch when upgrading DSH.

## Verify

```powershell
curl.exe -sS https://example.com
# HTTP 200

Set-Content "$env:USERPROFILE\Desktop\t.txt" x
# access denied
```

## Known limitations

- The built-in curl and `Invoke-WebRequest` cannot use HTTPS: use the bundled `curl.exe`, python or node.
- git over HTTPS needs `git config --global http.sslBackend openssl` first.
- `C:\Users\Public` stays writable (same as workspace-write).
- WMI is unavailable (same as workspace-write).

## Uninstall

```powershell
.\uninstall.ps1
```

Remove the bundle or the `--patch` argument and restart DSH. The script restores engine files. If an older installer wrote the preset into your profile, check its backup before removing that preset manually.

## License

MIT. Files under `patches/` come from the `@deepseek-ai/dsh-*` packages (MIT, Copyright (c) 2026 DeepSeek); keep their copyright notice when redistributing.

---

If you find this useful, a ⭐ Star would be appreciated.
