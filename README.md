**简体中文** · [English](README.en.md)

<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/freefall-logo-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/freefall-logo-light.png">
    <img src="assets/freefall-logo-light.png" alt="Freefall" width="320">
  </picture>
</h1>

<p align="center">
  <a href="https://github.com/hatimwen/freefall/actions/workflows/ci.yml"><img src="https://github.com/hatimwen/freefall/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple" alt="macOS 14 or later">
</p>

## Freefall 中文版 · hatimwen

Freefall 是一款可以看屏幕、听语音并操作 Mac 的桌面助手。输入或说出任务后，可以先看它准备做什么，再决定是否允许它操作。这个版本基于 [walidboulanouar/freefall](https://github.com/walidboulanouar/freefall)，发布标签以 `-hatimwen` 结尾。

**[下载 macOS 版](https://github.com/hatimwen/freefall/releases/latest/download/Freefall-macOS.dmg)** · [Windows 预览版](https://github.com/hatimwen/freefall/releases/latest/download/Freefall-windows-x64.msi) · [Linux 预览版](https://github.com/hatimwen/freefall/releases/latest/download/Freefall-linux-x86_64.AppImage) · [所有版本与校验文件](https://github.com/hatimwen/freefall/releases)

本分支的中文界面、CC Switch 导入和自定义 API 适用于 Apple 芯片 Mac，需要 macOS 14 或更高版本。Windows 和 Linux 使用独立的预览客户端。

<p align="center">
  <img src="assets/freefall-hook-talk-small.gif" alt="用语音让 Freefall 在屏幕上操作的演示" width="420">
</p>

## 安装与首次使用

1. 下载 DMG 和同一版本的 `SHA256SUMS`。运行 `shasum -a 256 Freefall-macOS.dmg` 核对文件。
2. 将 Freefall 拖入“应用程序”，从那里启动。公开版使用临时签名，未经 Apple 公证。若系统拦截，请确认来源后在“系统设置 → 隐私与安全性”中选择“仍要打开”。
3. 在首次设置页顶部或“设置 → 通用 → 界面语言”切换简体中文、English 或跟随系统。语音识别语言单独设置。
4. 按需开启辅助功能、屏幕录制和麦克风权限。第一次可以选“演示模型”体验离线流程，再用“预演”查看真实模型的计划。

## 配置模型

### 从 CC Switch 导入

在首次设置页，或“设置 → 通用”和“设置 → 模型”顶部选择 **自定义 API**。

1. 点击 **从 CC Switch 导入**。Freefall 只读访问本机 `~/.cc-switch` 中当前选中的 Codex 服务商，填入地址、协议和 API 密钥。该配置需要包含 API 密钥。
2. 新建和导入时默认使用 `gpt-6.1-terra`。点击模型框右侧的箭头，可以选回服务商原来的模型，也可以直接输入模型 ID。列表是建议值，模型可用性由服务商决定。
3. 核对请求地址，点击 **保存 API 设置**。每个地址的密钥分别保存在 macOS 登录钥匙串中。更改导入的地址会清空待保存的密钥。切换 CC Switch 服务商后，请重新导入。

### 手动配置或使用 Codex CLI

- **手动配置**。输入接口地址（如 `https://api.example.com/v1`）、模型 ID 和 API 密钥。选择 Responses 或 Chat Completions。端点需要支持流式回复和图片输入。仅本机回环地址允许 HTTP。
- **Codex CLI**。已登录的用户可以选择“使用我的 ChatGPT 套餐”。将模型保留为 `default` 时由本机 Codex 决定模型和服务商。切换 CLI 配置后可重启 Freefall。这条路径与自定义 API 独立。

## 权限与隐私

在 **设置 → 隐私** 或首次向导中查看当前 Freefall 的路径和权限。授权页面显示的是当前进程实际可用的权限。

1. 从系统设置返回，或点 **重新检查**。Freefall 会用同一份应用启动一个只读检查进程，复查辅助功能、屏幕录制和麦克风。检查不会截屏、录音或请求新权限。
2. 两次读数有差异时，页面会列出需要重启才能生效的项目。结束当前任务后点 **重启 Freefall**。
3. 开关已打开却仍显示未授权时，旧条目可能绑定了另一份应用或旧签名。点 **在访达中显示** 核对副本，再点 **复制路径**。在系统设置的“辅助功能”或“屏幕与系统音频录制”中，选中旧的 Freefall，按减号移除，再点加号。按 ⇧⌘G，粘贴路径，选择这份应用。需要时重启，再点 **重新检查**。
4. 麦克风请从 Freefall 点 **允许** 或进入系统设置开启。只用文字输入可以先跳过。钥匙串授权单独管理，保存的 API 密钥由启动本地服务的 Freefall 读取。

macOS 版在本机编码画面前遮挡能识别的密码框，包括 Chrome 等 Chromium 浏览器中可识别的密码框。辅助功能不可用或当前焦点无法安全判断时会暂停发送画面，助手也会暂停使用该画面规划操作。网页自定义控件和其他未被识别的内容仍可能出现在画面中，请事先关闭敏感窗口。

开启“自动启动本地服务”时，Freefall 只连接自己启动并完成身份校验的本地服务。若端口已被占用，可在“设置 → 模型 → 本地服务”切换空闲端口。**自定义 API** 需要保持自动启动开启。

- **预演**会把屏幕图像和任务发给选定服务商，展示操作计划，不执行鼠标或键盘操作。
- **后台模式**可在支持的应用里操作。**直接控制**使用真实鼠标和键盘。连按两次 Esc 可停止任务。
- 使用私密模式可以限定共享的应用。实时模式开启时会持续发送画面和语音，请先核对接收方。语音转写和安全检查可分别使用其他服务。
- 保存配置不会验证模型可用性。连接失败时，请检查实际请求地址、模型权限和本机服务端口。

## 从源码运行

安装 Xcode 命令行工具和 Python 3.11 或更高版本，或使用 uv。

```bash
git clone https://github.com/hatimwen/freefall.git
cd freefall
make app
open app/build/Freefall.app
```

在同一台 Mac 上反复构建时，可用 `make app-stable` 保持本机签名身份。该身份只用于本机构建。使用 `app/scripts/test.sh` 运行 Swift 测试。

激活项目虚拟环境后也可以使用命令行。

```bash
source .venv/bin/activate
freefall doctor
freefall run --provider fake:demo --decider local --text hi
```

## 更多资料

[命令行](README.en.md#command-line) · [本地语音](README.en.md#voice-that-stays-on-your-mac) · [实时模式](README.en.md#live-mode-preview) · [MCP](README.en.md#use-it-from-other-agents-mcp) · [命令语法](README.en.md#command-grammar) · [数据流向](README.en.md#what-leaves-your-computer) · [安全机制](README.en.md#safety) · [常见问题](README.en.md#faq)

欢迎参考[贡献指南](CONTRIBUTING.md)提交改进。项目遵循 [MIT 许可证](LICENSE)。
