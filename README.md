# Kitty / 终端环境一键还原包

一套可在**全新安装的 Deepin（x86_64）**上一键还原的 Kitty 完整终端环境：Kitty 本体、Maple 字体、DinkDonk 深浅主题图标、Starship 提示符、bash/fzf/zoxide、全部 CLI 工具，以及统一的 Tokyo Night 配置。

直接从 GitHub 克隆即可使用，不需要另外下载二进制或配置：

```bash
git clone https://github.com/ldmuggle/deepin-kitty-backup.git
cd deepin-kitty-backup
./restore.sh --install-deps
```

`--install-deps` 会在缺少系统组件时调用 `sudo apt-get` 自动安装（会提示输入 sudo 密码）。克隆后也可以直接 `./restore.sh`，脚本会列出缺失项让你决定。

- 备份时间：2026-12-20
- 源环境：Deepin 25 X11 / x86_64 / 用户 `lddeepin`
- 仓库内容：用户态文件约 472 MB（全部随 Git 仓库分发，离线可用）
- 完整性清单：`SHA256SUMS`；版本记录：`manifest.json`

## 还原命令

> 全新的 Deepin 如果还没有 git，先执行：`sudo apt-get update && sudo apt-get install -y git`

```bash
git clone https://github.com/ldmuggle/deepin-kitty-backup.git
cd deepin-kitty-backup
./restore.sh --install-deps
```

可选参数：

- `--install-deps`：缺少系统组件时自动用 `sudo apt-get install` 安装
- `--no-deps`：跳过系统组件检查
- `--skip-gui`：不启动 D-Bus 图标监听器（无桌面会话/测试时用）
- `-h` / `--help`：显示帮助

还原脚本**必须用普通用户运行，不要 `sudo ./restore.sh`**；需要安装系统包时脚本会单独调用 `sudo apt-get`。

## 自足性说明

- **用户态文件完全自足**：Kitty 本体、字体、Starship、CLI 工具和全部配置都在仓库 `payload/` 内，不需要再从网上下载任何发布包；只有 `git clone` 需要网络。
- **不是零命令**：`git clone` 只下载仓库，必须再运行一次 `./restore.sh` 才会写入 HOME 并完成配置。
- **系统前提**：Deepin 25 x86_64 桌面环境；glibc、X11/Wayland、OpenGL、fontconfig 等桌面基础库由系统自带。
- **可选系统组件**：主题图标监听需要 `python3-dbus`、`python3-gi`、`gir1.2-gdkpixbuf-2.0`；yazi 视频/PDF/压缩包预览需要 `ffmpeg`、`poppler-utils`、`p7zip-full` 等。`--install-deps` 会用 apt 安装缺失项（需要网络和 sudo 权限）；完全离线可用 `--no-deps`，但图标会固定深色，yazi 部分预览不可用。
- **登录态**：GitHub CLI 的 token 不包含在仓库中；纯 Kitty 使用不需要它，需要 GitHub 面板/推送时再执行 `gh auth login`。

## 还原后会得到什么

| 组件 | 内容 |
|---|---|
| Kitty 0.51.1 | `~/.local/opt/kitty`、`~/.local/bin/kitty` 包装脚本（Fcitx5 输入、兼容 `-e`）、`~/.local/bin/kitten` |
| Kitty 配置 | `~/.config/kitty/kitty.conf`：Maple Mono NF CN、11.5 字号、Tokyo Night、Powerline 底部标签栏、Shell integration、bat 滚动分页器、右键粘贴 |
| 主题图标联动 | `~/.local/bin/kitty-theme-icon`、`~/.local/share/kitty-theme-icons/`、DinkDonk 图标、`~/.config/autostart/kitty-theme-icon.desktop`，深浅主题自动切换图标 |
| 字体 | Maple Mono NF CN Regular/Bold/Italic/BoldItalic（`~/.local/share/fonts/truetype/maple-mono-nf-cn/`） |
| Shell | `~/.bashrc`、`~/.bash_aliases`、`~/.inputrc`：`~/.local/bin` PATH、历史记录增强、eza/bat 别名、yazi `y` 包装、fzf/zoxide/Starship 初始化 |
| Starship 1.28.1 | `~/.local/bin/starship`、`~/.config/starship.toml`：Tokyo Night 双行提示符 + directory/git_branch/git_status/time/nodejs/python/rust/package/docker_context/kubernetes 等模块 |
| CLI 工具 | `fzf 0.76.0`、`zoxide 0.11.0`、`eza 0.23.5`、`bat 0.27.0`、`fd 10.5.2`、`ripgrep 16.0.0`、`delta 0.25.0`、`btop 1.4.8`、`yazi 26.9.1`+`ya`、`lazygit 0.68.0`、`zellij 0.46.1`、`gh 2.108.0` |
| 工具配置 | bat 自定义 Tokyo Night 主题、btop Tokyo Night 主题、zellij Tokyo Night、lazygit delta 分页器、fd/rg/bat bash 补全 |
| Git | 全局 `core.pager=delta`、语法主题 `tokyo-night`、行号/导航、`zdiff3`、GitHub/Gist 凭据助手指向随包 `gh` |

## 还原后的步骤

1. 新开一个 **Kitty** 窗口（或在已有 bash 里执行 `exec bash`），加载新的 Starship、别名、fzf 和 zoxide
2. GitHub CLI **登录态不包含在备份中**（避免把 token 写进公开仓库），使用前运行：

   ```bash
   gh auth login
   ```

3. 如果桌面启动器里没有 Kitty，可在应用菜单中搜索 Kitty 并固定到 Dock；需要在 Deepin 控制中心/默认程序里把 Kitty 设为默认终端
4. 图标监听器已安装并设为登录自启；还原脚本在当前桌面会话里会尝试立即启动一次
5. 下次登录后主题变化会自动切换 DinkDonk 图标

## 系统依赖

Kitty 本体、字体、渲染和 CLI 工具均随仓库离线包含；下面这些系统组件主要用于图标监听和 yazi 预览，Deepin 基础系统可能没有：

- 图标监听：`python3-dbus`、`python3-gi`、`gir1.2-gdkpixbuf-2.0`、`xdotool`（可选，用于改运行中窗口图标）
- yazi 预览：`ffmpeg`（视频）、`p7zip-full`（压缩包）、`poppler-utils`（PDF）、`jq`、`file`、`unzip`
- 其他：`fontconfig`、`desktop-file-utils`、`git`

`--install-deps` 会检查缺失并调用：

```bash
sudo apt-get update
sudo apt-get install -y python3-dbus python3-gi gir1.2-gdkpixbuf-2.0 xdotool ffmpeg p7zip-full poppler-utils jq file unzip fontconfig desktop-file-utils git
```

## 明确不包含

- `~/.config/gh/`、DSH 凭据、SSH/GPG 密钥、浏览器登录态等任何凭据
- WezTerm 和 `~/.local/opt/wezterm`
- DSH TUI profile、已安装插件、会话记录（`~/.dsh`、`~/.dsh-tui`）
- Deepin Zones 项目与启动项
- 工作区文件、个人数据

如果之后要把 DSH TUI 插件/主题也做成还原项，可以单独补一个 profile 备份脚本。

## 还原机制与回滚

- 还原前会把将被覆盖的配置复制到 `~/.local/state/kitty-backup/restore-<时间戳>/`
- `~/.local/bin`、`~/.local/opt/{kitty,btop,gh}`、字体和图标资源会直接写入目标 HOME
- 配置中的 `/home/lddeepin` 会被自动替换为当前用户的 `$HOME`，所以新机器用不同用户名也可以
- 只查看内容：直接浏览 `payload/`，其中 `payload/home/` 对应目标 `~/`，`payload/opt/` 对应 `~/.local/opt/`
- 单独校验完整性：

  ```bash
  cd payload && sha256sum -c ../SHA256SUMS
  ```

## 包结构

```text
deepin-kitty-backup/
├── README.md
├── restore.sh          # 一键还原
├── SHA256SUMS          # payload 完整性校验
├── manifest.json       # 版本与来源记录
└── payload/
    ├── home/           # 对应目标 ~/
    └── opt/            # 对应目标 ~/.local/opt/{kitty,btop,gh}
```

## 第三方组件许可

随包的 Kitty、Starship、yazi、lazygit、zellij、gh 等二进制及 Maple Mono 字体分别遵循各自原项目的许可证（如 GPL/MIT/OFL），本仓库仅做个人环境备份与还原分发，未修改其许可证。
