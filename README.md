# dsh-plugin-net-access

[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/Gumiho12345/dsh-plugin-net-access?style=social&label=Star)](https://github.com/Gumiho12345/dsh-plugin-net-access/stargazers)
[![Awesome DSH Plugin](https://beancookie.github.io/awesome-dsh-plugin/badge.svg)](https://beancookie.github.io/awesome-dsh-plugin)
[![npm version](https://img.shields.io/npm/v/dsh-plugin-net-access.svg)](https://www.npmjs.com/package/dsh-plugin-net-access)

[English](README.en.md) | 简体中文

在 Windows 的 DeepSeek Harness `0.2.2-rc.5` 中，插件让 **仅可查看** 和 **工作区内修改** 使用 LibreSSL 版 `curl.exe` 访问 HTTPS。DSH 保留原生权限列表和默认值，Windows 文件写入限制和审批规则保持原样。

## 安装

在 DSH 的「插件」页导入 `github:xinbai-blank/dsh-plugin-net-access` 并批准安装脚本，也可以用 CLI 安装：

```powershell
dsh plugin --profile web add "github:xinbai-blank/dsh-plugin-net-access"
```

如果 CLI 报 `ERR_PNPM_IGNORED_BUILDS`，将日志所指 `pnpm-workspace.yaml` 中 `allowBuilds` 下该包的完整标识设为 `true`，再重跑命令。GitHub 包标识包含提交 SHA，升级时可能需要重新批准。若锁文件仍使用旧提交，可在仓库地址后加 `#<完整提交 SHA>`。

安装脚本会校验版本、准备工具箱并修补引擎。**安装完成后重启 DSH**。从源码安装或需要手动配置时，可运行 `./setup.ps1`，也可用 `./install.ps1 -Check` 预检。使用自备工具箱时，启动 DSH 前把 `DSH_NETACCESS_TOOLBIN` 设为工具箱的绝对路径。

升级时，安装器会用备份识别并替换旧补丁。旧会话里的 `net-access` 记录按其原有的 `workspace-write` 文件权限读取。手动加过 `net-access` 权限条目的用户需从自定义 profile 中移除该条目。

## 验证

分别在 **仅可查看** 和 **工作区内修改** 会话中执行：

```powershell
(Get-Command curl.exe).Source
curl.exe --version
curl.exe -fsS https://example.com
```

默认工具路径是 `%USERPROFILE%\.dsh\netaccess-tools\bin\curl.exe`，版本输出应包含 `LibreSSL`。显式调用系统目录里的 curl 或 `Invoke-WebRequest` 仍会使用 Schannel。

## 卸载

运行 `./uninstall.ps1` 恢复引擎文件，移除 DSH 中的 bundle 后重启 DSH。

## 许可

MIT。`patches/` 目录里的文件来自 `@deepseek-ai/dsh-*`（MIT，Copyright (c) 2026 DeepSeek），使用/分发时请保留相应署名。

---

觉得有用的话，欢迎点个 ⭐ Star 支持一下。
