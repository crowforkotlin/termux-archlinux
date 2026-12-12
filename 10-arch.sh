#!/data/data/com.termux/files/usr/bin/sh
# Termux:Boot 开机脚本，放在 ~/.termux/boot/ 下，按文件名排序执行。
# 前提：Termux:Boot 已安装并至少手动打开过一次；系统设置里给它开“自启动”。

export HOME="${HOME:-/data/data/com.termux/files/home}"
export PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
export PATH="$PREFIX/bin:$PATH"

# 等系统启动、存储挂载完成；个别 ROM 启动慢可改大
sleep 15

# 启动 Arch 后台会话；日志在 ~/.archctl-boot.log
"$PREFIX/bin/archctl" start >>"$HOME/.archctl-boot.log" 2>&1
