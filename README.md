# dsh-plugin-net-access

[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Gumiho12345/dsh-plugin-net-access?style=social&label=Star)](https://github.com/Gumiho12345/dsh-plugin-net-access/stargazers)
[![Awesome DSH Plugin](https://beancookie.github.io/awesome-dsh-plugin/badge.svg)](https://beancookie.github.io/awesome-dsh-plugin)
[![npm version](https://img.shields.io/npm/v/dsh-plugin-net-access.svg)](https://www.npmjs.com/package/dsh-plugin-net-access)

[English](README.en.md) | 简体中文

DSH 的权限模式补丁：新增 **Net Access** 模式，在保持 workspace-write 文件写保护的基础上，恢复沙箱内的 HTTPS 访问。

DSH 的 Windows 沙箱（workspace-write）会拦截走 Schannel 的 HTTPS 请求（报 `0x8009030E`），系统自带的 curl 和 Invoke-WebRequest 都无法使用。Net Access 模式的文件写保护与 workspace-write 一致，同时让沙箱内的 HTTPS 恢复正常。本分支支持 Windows 上的 DSH `0.2.2-rc.5`。

## 作用

- 沙箱内 `curl.exe` 可正常访问 HTTPS
- 文件写保护与 workspace-write 一致：工作区外写入被拒
- 权限选择器新增 **Net Access** 选项
- python / node 的 HTTPS 不受影响

## 原理

保持 workspace-write 的沙箱令牌不变，只把 OpenSSL 版 curl 注入沙箱环境的 PATH，让 HTTPS 不再经过被拦截的 Schannel。完整技术说明见 [docs/findings-zh.md](docs/findings-zh.md)。

## 安装

在 DSH 的「插件」页导入 `github:xinbai-blank/dsh-plugin-net-access`，并在提示时允许执行该包的安装脚本。也可以用 CLI 安装：

```powershell
dsh plugin --profile web add "github:xinbai-blank/dsh-plugin-net-access"
```

如果 CLI 报 `ERR_PNPM_IGNORED_BUILDS`，请在日志所指的 `pnpm-workspace.yaml` 的 `allowBuilds` 下，将该包的完整标识对应的值设为 `true`，再重跑命令。GitHub 安装的标识包含提交 SHA，更新后可能需要重新批准。

从 `0.3.1` 起，获准执行的 `postinstall` 会自动准备工具箱并修补本机 DSH 引擎。完成后重启 DSH 即可选择 **Net Access**。如果安装脚本被禁用，可以手动运行已安装包内的 `setup.ps1`。

从 GitHub 下载源码时，可以直接运行：

```powershell
.\setup.ps1
```

`setup.ps1` 校验 DSH 版本和结构锚点，备份并修补引擎文件，再从 curl.se 下载非 Schannel 版 curl 到 `%USERPROFILE%\.dsh\netaccess-tools\bin\`。可用 `install.ps1 -Check` 预检，或通过 `-DshRoots` 指定引擎依赖所在的 `node_modules\@deepseek-ai` 目录。自备工具箱时，可使用 `-SkipDownload`，并在启动 DSH 前把 `DSH_NETACCESS_TOOLBIN` 设为工具箱的绝对路径。

安装后需要**完全重启 DSH**。从 npm 安装时照常启动 Web。直接使用仓库时，从仓库目录运行 `dsh --profile web --patch ./plugin/cordis.patch.yml`。默认使用 `workspace-write` 的 Windows Web profile 会为新会话选择 **Net Access**，适用于标准、PTC、极简、创造和使用同一 Host 权限服务的自定义 Agent 预设。已有会话保留原权限。显式设置的部署模式或用户默认权限仍然优先。也可以在会话中执行 `/permission net-access` 手动切换。

权限预设通过 bundle 或 `--patch` 加载。已有 profile 覆盖 `permission` 行时，请将 `net-access` 条目合并到自己的 `presets` 中。升级 DSH 后，请使用与新版本匹配的插件补丁。

## 验证

```powershell
curl.exe -sS https://example.com
# HTTP 200

Set-Content "$env:USERPROFILE\Desktop\t.txt" x
# 拒绝访问
```

## 已知限制

- 系统自带的 curl 和 `Invoke-WebRequest` 不能用 HTTPS：请用本插件带的 `curl.exe`、python 或 node。
- git 的 HTTPS 需要先执行 `git config --global http.sslBackend openssl`。
- `C:\Users\Public` 可写（workspace-write 也一样）。
- WMI 不可用（和 workspace-write 一样）。

## 卸载

```powershell
.\uninstall.ps1
```

移除 DSH 中的 bundle 或启动命令中的 `--patch`，再重启 DSH。卸载脚本恢复引擎文件。若之前使用旧版安装器写入过 profile，请先核对旧版备份，再手动移除旧预设。

## 许可

MIT。`patches/` 目录里的文件来自 `@deepseek-ai/dsh-*`（MIT，Copyright (c) 2026 DeepSeek），使用/分发时请保留相应署名。

---

觉得有用的话，欢迎点个 ⭐ Star 支持一下。
