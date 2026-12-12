#!/data/data/com.termux/files/usr/bin/bash
# install.sh — 一键安装/更新 Termux + Arch Linux ARM 后台常驻
#
# 在仓库目录运行:
#   bash install.sh
# 或从 GitHub 直接运行:
#   curl -fsSL -o /tmp/termux-arch-install.sh https://raw.githubusercontent.com/crowforkotlin/termux-archlinux/main/install.sh && bash /tmp/termux-arch-install.sh
#
# 选项:
#   --skip-container  不检查/安装 Arch 容器
#   --force           覆盖已有的 ~/bin/entry.sh
#   --start           安装完立即 archctl start
#   -h, --help        显示帮助
#
# 环境变量:
#   TERMUX_ARCH_REPO    默认 crowforkotlin/termux-archlinux（fork/改名后改这里）
#   TERMUX_ARCH_BRANCH  默认依次尝试 main、master
set -eu

REPO="${TERMUX_ARCH_REPO:-crowforkotlin/termux-archlinux}"
BRANCH="${TERMUX_ARCH_BRANCH:-}"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
HOME_DIR="${HOME:-/data/data/com.termux/files/home}"
DISTRO="archlinuxarm"
RUNTIME="$PREFIX/var/lib/proot-distro"
PD="$PREFIX/bin/proot-distro"

FORCE=0
SKIP_CONTAINER=0
START=0

usage() {
  cat <<'EOF'
用法: bash install.sh [选项]

  --skip-container  不检查/安装 Arch 容器
  --force           覆盖已有的 ~/bin/entry.sh
  --start           安装完立即 archctl start
  -h, --help        显示帮助

从 GitHub 直接运行:
  curl -fsSL -o /tmp/termux-arch-install.sh https://raw.githubusercontent.com/crowforkotlin/termux-archlinux/main/install.sh && bash /tmp/termux-arch-install.sh
EOF
}

for arg in "$@"; do
  case "$arg" in
    --skip-container) SKIP_CONTAINER=1 ;;
    --force)          FORCE=1 ;;
    --start)          START=1 ;;
    -h|--help)        usage; exit 0 ;;
    *) echo "未知参数: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

# 防止在 Arch 容器里误跑：proot-distro 会把内核版本伪装成 *PRoot-Distro
case "$(uname -r 2>/dev/null)" in
  *[Pp][Rr][Oo][Oo][Tt]*)
    echo "检测到当前在 proot 容器内，请在 Termux 里运行本脚本。" >&2
    exit 1 ;;
esac

if [ ! -x "$PREFIX/bin/pkg" ]; then
  echo "请在 Termux 里运行本脚本。" >&2
  exit 1
fi

FETCH_DIR=""
cleanup() {
  if [ -n "$FETCH_DIR" ] && [ -d "$FETCH_DIR" ]; then
    rm -rf "$FETCH_DIR"
  fi
}
trap cleanup EXIT

fetch_repo() {
  local branches b work url dir
  FETCH_DIR="$(mktemp -d "${TMPDIR:-$PREFIX/tmp}/termux-arch.XXXXXX")"
  if [ -n "$BRANCH" ]; then
    branches="$BRANCH"
  else
    branches="main master"
  fi
  for b in $branches; do
    work="$FETCH_DIR/$b"
    mkdir -p "$work"
    url="https://codeload.github.com/${REPO}/tar.gz/refs/heads/${b}"
    echo "下载 ${REPO} (${b}) ..."
    if curl -fsSL -o "$work/repo.tar.gz" "$url"; then
      if tar -xzf "$work/repo.tar.gz" -C "$work" 2>/dev/null; then
        dir="$(find "$work" -mindepth 1 -maxdepth 1 -type d -print -quit)"
        if [ -n "$dir" ] && [ -f "$dir/archctl" ]; then
          echo "$dir"
          return 0
        fi
      fi
    fi
  done
  echo "下载仓库失败，请检查 TERMUX_ARCH_REPO / TERMUX_ARCH_BRANCH。" >&2
  return 1
}

# 仓库内运行就用本地文件；被 curl | bash 时自动拉仓库压缩包
SRC_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [ -z "$SRC_DIR" ] || [ ! -f "$SRC_DIR/archctl" ]; then
  SRC_DIR="$(fetch_repo)"
fi

if [ ! -x "$PD" ]; then
  echo "安装 proot-distro ..."
  "$PREFIX/bin/pkg" update -y || true
  "$PREFIX/bin/pkg" install -y proot-distro
fi
[ -x "$PD" ] || { echo "proot-distro 安装失败。" >&2; exit 1; }

if [ "$SKIP_CONTAINER" = 0 ]; then
  if [ ! -d "$RUNTIME/containers/$DISTRO/rootfs" ] \
     && [ ! -d "$RUNTIME/installed-rootfs/$DISTRO" ]; then
    echo "安装 Arch 容器（首次下载几百 MB）..."
    "$PD" install arfshl/archlinuxarm --name "$DISTRO"
  fi
fi

mkdir -p "$HOME_DIR/bin" "$HOME_DIR/.termux/boot"
# archctl 装到 $PREFIX/bin（Termux 默认 PATH）；顺手清掉旧版的 ~/bin/archctl
rm -f "$HOME_DIR/bin/archctl" "$HOME_DIR/.termux/boot/10-arch.sh"
cp -f "$SRC_DIR/archctl" "$PREFIX/bin/archctl"
cp -f "$SRC_DIR/10-arch.sh" "$HOME_DIR/.termux/boot/10-arch.sh"

if [ "$FORCE" = 1 ] || [ ! -f "$HOME_DIR/bin/entry.sh" ]; then
  rm -f "$HOME_DIR/bin/entry.sh"
  cp -f "$SRC_DIR/entry.sh" "$HOME_DIR/bin/entry.sh"
  echo "已写入 ~/bin/entry.sh"
else
  echo "保留已有 ~/bin/entry.sh（--force 可覆盖）"
fi

chmod 755 "$PREFIX/bin/archctl" "$HOME_DIR/bin/entry.sh" \
          "$HOME_DIR/.termux/boot/10-arch.sh"

cat <<'EOF'

完成。

还需要手动设置一次：
  1. 打开一次 Termux:Boot（注册开机广播）
  2. 系统设置 → 应用管理 → Termux / Termux:Boot：自启动开、省电无限制
  3. 最近任务里给 Termux 上锁

然后：
  archctl start      # 现在启动
  archctl status     # 查看状态
  archctl shell      # 进入 Arch；首次建议 pacman -Syu

开机自启脚本: ~/.termux/boot/10-arch.sh
EOF

if [ "$START" = 1 ]; then
  "$HOME_DIR/bin/archctl" start
fi
