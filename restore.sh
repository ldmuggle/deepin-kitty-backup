#!/usr/bin/env bash
# Kitty / terminal environment one-click restore for a fresh Deepin (x86_64)
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PAYLOAD_DIR="$SCRIPT_DIR/payload"
TARGET_HOME="${HOME:?HOME is not set}"
BACKUP_TS="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$TARGET_HOME/.local/state/kitty-backup/restore-$BACKUP_TS"
INSTALL_DEPS="prompt" # prompt | yes | no
SKIP_GUI=0

log()  { printf '\033[1;34m[kitty-backup]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[kitty-backup]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[kitty-backup]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
用法: ./restore.sh [选项]

把 Kitty 终端环境和全部终端配置还原到当前用户的 HOME。

选项:
  --install-deps   缺少系统组件时用 sudo apt-get 自动安装
  --no-deps        不检查/安装系统组件
  --skip-gui       跳过 D-Bus/图标监听器启动（无桌面会话或测试时用）
  -h, --help       显示帮助

凭据（gh token、SSH/GPG 密钥、浏览器登录态）不会包含在备份里。
还原 GitHub 面板前请运行: gh auth login
EOF
}

for arg in "$@"; do
    case "$arg" in
        --install-deps) INSTALL_DEPS="yes" ;;
        --no-deps)      INSTALL_DEPS="no" ;;
        --skip-gui)     SKIP_GUI=1 ;;
        -h|--help)      usage; exit 0 ;;
        *)              echo "未知选项: $arg" >&2; usage >&2; exit 2 ;;
    esac
done

[ "$(id -u)" -ne 0 ] || die "请用普通用户运行，不要用 sudo 运行整个脚本；安装系统依赖时脚本会单独调用 sudo apt-get。"
[ "$(uname -s)" = "Linux" ] || die "此备份仅适用于 Linux / Deepin。"
[ "$(uname -m)" = "x86_64" ] || die "备份内的二进制是 x86_64 版本，当前架构为 $(uname -m)，无法直接还原。"
[ -d "$PAYLOAD_DIR" ] || die "找不到 payload 目录: $PAYLOAD_DIR"

# ---------- 1. 校验备份完整性 ----------
if [ -f "$SCRIPT_DIR/SHA256SUMS" ] && command -v sha256sum >/dev/null 2>&1; then
    log "校验备份文件完整性..."
    (cd "$PAYLOAD_DIR" && sha256sum --quiet -c "$SCRIPT_DIR/SHA256SUMS") || die "备份文件校验失败，可能复制/解压不完整。"
fi

# ---------- 2. 检查系统依赖 ----------
MISSING_PKGS=()
add_missing() {
    local pkg="$1" old
    for old in "${MISSING_PKGS[@]:-}"; do
        [ "$old" = "$pkg" ] && return 0
    done
    MISSING_PKGS+=("$pkg")
}
check_cmd() {
    command -v "$1" >/dev/null 2>&1 || add_missing "$2"
}

if [ "$INSTALL_DEPS" != "no" ]; then
    check_cmd fc-cache fontconfig
    check_cmd update-desktop-database desktop-file-utils
    check_cmd xdotool xdotool
    check_cmd git git
    check_cmd ffmpeg ffmpeg
    check_cmd 7z p7zip-full
    check_cmd pdftoppm poppler-utils
    check_cmd jq jq
    check_cmd file file
    check_cmd unzip unzip
    if ! command -v python3 >/dev/null 2>&1; then
        add_missing python3
        add_missing python3-dbus
        add_missing python3-gi
        add_missing gir1.2-gdkpixbuf-2.0
    elif ! python3 -c 'import dbus, gi; gi.require_version("GdkPixbuf", "2.0"); from gi.repository import GdkPixbuf' >/dev/null 2>&1; then
        add_missing python3-dbus
        add_missing python3-gi
        add_missing gir1.2-gdkpixbuf-2.0
    fi

    if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
        warn "缺少部分系统组件: ${MISSING_PKGS[*]}"
        do_install=0
        case "$INSTALL_DEPS" in
            yes) do_install=1 ;;
            prompt)
                if [ -t 0 ] && command -v sudo >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1; then
                    printf '是否现在用 sudo apt-get 安装这些系统组件？[Y/n] '
                    read -r answer || answer="y"
                    case "${answer:-y}" in
                        [Nn]*) do_install=0 ;;
                        *)     do_install=1 ;;
                    esac
                fi
                ;;
        esac
        if [ "$do_install" = 1 ] && command -v apt-get >/dev/null 2>&1; then
            sudo apt-get update
            sudo apt-get install -y "${MISSING_PKGS[@]}"
        else
            warn "未自动安装。可手动执行：sudo apt-get update && sudo apt-get install -y ${MISSING_PKGS[*]}"
        fi
    fi
fi

# ---------- 3. 备份会被覆盖的配置 ----------
backup_existing() {
    local rel="$1"
    local src="$TARGET_HOME/$rel"
    if [ -e "$src" ] || [ -L "$src" ]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        cp -a "$src" "$BACKUP_DIR/$rel"
    fi
}

mkdir -p "$TARGET_HOME/.local/share" "$TARGET_HOME/.local/bin" "$TARGET_HOME/.config"
for rel in \
    .bashrc .bash_aliases .inputrc .gitconfig .config/starship.toml \
    .config/kitty .config/bat/themes/tokyo-night.tmTheme \
    .config/btop/btop.conf .config/btop/themes/tokyo-night.theme \
    .config/zellij/config.kdl .config/lazygit/config.yml \
    .config/autostart/kitty-theme-icon.desktop \
    .local/share/applications/kitty.desktop \
    .local/bin/kitty .local/bin/kitty-theme-icon; do
    backup_existing "$rel"
done

copy_file() {
    local rel="$1" mode="${2:-0644}"
    mkdir -p "$TARGET_HOME/$(dirname "$rel")"
    install -m "$mode" "$PAYLOAD_DIR/home/$rel" "$TARGET_HOME/$rel"
}

install_tree() {
    local rel="$1"
    rm -rf "${TARGET_HOME:?}/$rel"
    mkdir -p "$(dirname "$TARGET_HOME/$rel")"
    cp -a "$PAYLOAD_DIR/home/$rel" "$TARGET_HOME/$rel"
}

# ---------- 4. 安装 Kitty 本体与主题/配置 ----------
log "安装 Kitty 本体与主题/图标..."
for d in kitty btop gh; do
    dest="$TARGET_HOME/.local/opt/$d"
    mkdir -p "$(dirname "$dest")"
    rm -rf "$dest"
    cp -a "$PAYLOAD_DIR/opt/$d" "$dest"
done

install_tree ".config/kitty"
copy_file ".config/starship.toml" 0600
copy_file ".config/bat/themes/tokyo-night.tmTheme"
copy_file ".config/btop/btop.conf"
copy_file ".config/btop/themes/tokyo-night.theme"
copy_file ".config/zellij/config.kdl"
copy_file ".config/lazygit/config.yml"
copy_file ".local/share/applications/kitty.desktop"
copy_file ".config/autostart/kitty-theme-icon.desktop"

install_tree ".local/share/kitty-theme-icons"
install_tree ".local/share/fonts/truetype/maple-mono-nf-cn"

for f in bat fd rg; do
    copy_file ".local/share/bash-completion/completions/$f"
done

# ---------- 5. 安装命令行工具与 shell 配置 ----------
log "安装命令行工具与 shell 配置..."
cp -a "$PAYLOAD_DIR/home/.local/bin/." "$TARGET_HOME/.local/bin/"
chmod 0755 "$TARGET_HOME/.local/bin/kitty" "$TARGET_HOME/.local/bin/kitty-theme-icon"

ln -sfn "$TARGET_HOME/.local/opt/kitty/bin/kitten" "$TARGET_HOME/.local/bin/kitten"
ln -sfn "$TARGET_HOME/.local/opt/btop/bin/btop" "$TARGET_HOME/.local/bin/btop"
ln -sfn "$TARGET_HOME/.local/opt/gh/bin/gh" "$TARGET_HOME/.local/bin/gh"

copy_file ".bashrc"
copy_file ".bash_aliases" 0600
copy_file ".inputrc" 0600

# 把备份机绝对路径替换成当前用户 HOME
for rel in \
    .local/bin/kitty .config/kitty/kitty.conf \
    .config/autostart/kitty-theme-icon.desktop \
    .local/share/applications/kitty.desktop .bashrc; do
    f="$TARGET_HOME/$rel"
    [ -f "$f" ] || continue
    sed -i "s#/home/lddeepin#${TARGET_HOME}#g" "$f"
done

# ---------- 6. 字体 / 图标 / 主题缓存 ----------
log "刷新字体缓存..."
if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$TARGET_HOME/.local/share/fonts" >/dev/null 2>&1 || warn "fc-cache 执行失败，可稍后手动执行 fc-cache -f"
fi

# 先应用深色图标兜底，再尝试让监听器按当前系统主题切换
rendered="$TARGET_HOME/.local/share/kitty-theme-icons/rendered/dark"
hicolor="$TARGET_HOME/.local/share/icons/hicolor"
for size in 16 24 32 48 64 128 256 512; do
    dst="$hicolor/${size}x${size}/apps/kitty.png"
    mkdir -p "$(dirname "$dst")"
    cp -f "$rendered/${size}.png" "$dst"
done
mkdir -p "$hicolor/256x256/apps"
cp -f "$rendered/256.png" "$hicolor/256x256/apps/kitty-dinkdonk.png"
cp -f "$rendered/512.png" "$TARGET_HOME/.config/kitty/kitty.app.png"
cp -f "$rendered/128.png" "$TARGET_HOME/.config/kitty/kitty.app-128.png"
rm -f "$hicolor/scalable/apps/kitty.svg"

if [ "$SKIP_GUI" = 0 ] && [ -n "${DISPLAY:-}" ] && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    if python3 -c 'import dbus, gi; gi.require_version("GdkPixbuf", "2.0"); from gi.repository import GdkPixbuf' >/dev/null 2>&1; then
        python3 "$TARGET_HOME/.local/bin/kitty-theme-icon" --once >/dev/null 2>&1 || warn "图标监听器单次执行失败，保留深色图标"
        if command -v pgrep >/dev/null 2>&1 && ! pgrep -f "$TARGET_HOME/.local/bin/kitty-theme-icon" >/dev/null 2>&1; then
            nohup /usr/bin/python3 "$TARGET_HOME/.local/bin/kitty-theme-icon" >/dev/null 2>&1 &
            disown 2>/dev/null || true
            log "已启动主题图标监听器（下次登录由 autostart 自动启动）"
        fi
    else
        warn "缺少 python3 dbus/gi，主题图标将暂时固定为深色；安装 python3-dbus python3-gi gir1.2-gdkpixbuf-2.0 后重新登录即可恢复自动切换。"
    fi
fi

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$TARGET_HOME/.local/share/applications" >/dev/null 2>&1 || true
fi

if [ -x "$TARGET_HOME/.local/bin/bat" ]; then
    log "构建 bat 主题缓存..."
    env -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$TARGET_HOME" \
        "$TARGET_HOME/.local/bin/bat" cache --build >/dev/null 2>&1 || warn "bat cache 构建失败"
fi

if command -v git >/dev/null 2>&1; then
    log "配置 Git delta / Tokyo Night / gh 凭据助手..."
    git config --global core.pager delta
    git config --global interactive.diffFilter "delta --color-only"
    git config --global delta.navigate true
    git config --global delta.line-numbers true
    git config --global delta.syntax-theme tokyo-night
    git config --global merge.conflictStyle zdiff3
    for host in github.com gist.github.com; do
        key="credential.https://$host.helper"
        git config --global --unset-all "$key" >/dev/null 2>&1 || true
        git config --global --add "$key" ""
        git config --global --add "$key" "!$TARGET_HOME/.local/bin/gh auth git-credential"
    done
fi

# ---------- 7. 验收 ----------
log "验收安装结果..."
FAIL=0
for b in starship fzf zoxide eza bat fd rg delta btop yazi lazygit zellij gh; do
    if "$TARGET_HOME/.local/bin/$b" --version >/dev/null 2>&1; then
        printf '  ✓ %s\n' "$b"
    else
        printf '  ✗ %s\n' "$b"; FAIL=1
    fi
done
if "$TARGET_HOME/.local/bin/kitty" --version >/dev/null 2>&1; then
    printf '  ✓ kitty (%s)\n' "$("$TARGET_HOME/.local/bin/kitty" --version 2>/dev/null | head -1)"
else
    printf '  ✗ kitty\n'; FAIL=1
fi
if command -v fc-cache >/dev/null 2>&1 && fc-match "Maple Mono NF CN" 2>/dev/null | grep -qi 'Maple'; then
    printf '  ✓ 字体 Maple Mono NF CN\n'
else
    printf '  ! 字体匹配未确认，请新开终端后检查\n'
fi
if env -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$TARGET_HOME" \
    "$TARGET_HOME/.local/bin/bat" --list-themes 2>/dev/null | grep -qx 'tokyo-night'; then
    printf '  ✓ bat 主题 tokyo-night\n'
else
    printf '  ! bat 主题 tokyo-night 未确认\n'
fi

echo
if [ -d "$BACKUP_DIR" ]; then
    log "原有配置已备份到: $BACKUP_DIR"
fi
log "还原完成。"
cat <<'EOF'

下一步：
  1. 新开一个 Kitty 窗口，或在已有 bash 里执行 `exec bash`
  2. GitHub CLI 凭据未随包复制，使用 GitHub 面板前请执行：
         gh auth login
  3. 如果桌面启动器里没看到 Kitty，可在启动器/应用菜单中找到 Kitty 并固定到 Dock；
     如需设为默认终端，可在 Deepin 控制中心或默认程序中手动选择 Kitty。
  4. 主题图标监听器已安装并设置开机自启；以后登录 Deepin 会自动跟随深浅主题切换。

说明：本备份未包含 WezTerm、DSH TUI profile/插件/会话、Deepin Zones、浏览器数据、
工作区文件以及任何凭据；详见 README.md。
EOF

exit "$FAIL"
