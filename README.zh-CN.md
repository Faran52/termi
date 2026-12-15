# Termi

[English](README.md) · [اردو](README.ur.md) · **简体中文** · [Español](README.es.md) · [日本語](README.ja.md)

一款简洁、极简的 macOS 终端：用 Zig 编写的快速终端引擎，配以原生 Swift 界面。

需要 macOS 26 或更高版本，仅支持 Apple 芯片。

## 功能

- **标签页显示正在做什么。** 在标签页的右键菜单中为它选择颜色，标题和标签页右端的圆点都会变成该颜色。旋转图标表示命令正在运行，琥珀色圆点表示响铃，红色标记表示上一条命令失败。
- **每个终端下方的底栏。** 附加文件（其路径会输入到提示符中），查看 git 分支（有未提交的更改时显示圆点），以及上一条命令的结束状态和耗时。
- **设置窗口。** 系统设置风格的页面，支持搜索，直接修改 `settings.json` 并保留你的注释。
- **42 个主题。** “主题”页面提供预览卡片，主题可以跟随系统的浅色和深色外观。
- **Markdown 查看器。** 按住 Cmd 点击 Markdown 文件路径，即可在终端旁打开渲染后的文件。文件更改时会自动重新加载。
- **应用内更新。** 正式版会检查新版本，并在底栏中提供更新。
- **zsh 中的历史建议和 fzf。** 输入时显示来自历史记录的淡色建议，Ctrl+R、Ctrl+T 和 Alt+C 打开 fzf 列表。两者都随 Termi 提供，各自在设置中有开关；如果你自己的配置已加载它们，Termi 会自动让开。

![带有活动标记的彩色标签页](docs/screenshots/tabs.png)

![设置窗口](docs/screenshots/settings.png)

![主题页面](docs/screenshots/themes.png)

## 安装

从[最新版本](https://github.com/Faran52/termi/releases/latest)下载 `Termi-<版本>.dmg`，打开后将 Termi 拖到“应用程序”文件夹。

构建版本尚未经过公证，因此 macOS 会阻止首次打开。先打开 Termi 一次，然后前往“系统设置 > 隐私与安全性”，选择“仍要打开”。之后的更新会在应用内安装。

## 配置

设置保存在 `~/Library/Application Support/com.faran52.termi/settings.json`。它是支持注释（`//`、`/* */`）和尾随逗号的 JSON。旁边会写入一个 JSON Schema，因此 VS Code 等编辑器可以补全和检查每个键。设置窗口（Termi > 设置…，或 Cmd-,）编辑的是同一个文件。

你自己的主题放在 `settings.json` 旁边的 `themes` 文件夹中。

## 构建

需要 Xcode（含 Metal Toolchain 组件）、Zig 0.17 和 gettext。

```sh
zig build                                  # 调试构建：zig-out/Termi.app
zig build -Doptimize=ReleaseFast           # 正式构建
zig build test                             # Zig 和 Xcode 单元测试、lint 及格式检查
```

## 许可证

MIT。参见 [LICENSE](LICENSE)。

第三方代码及其许可证：[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
