# Termux + Arch Linux ARM 后台常驻

适用环境：arm64 Android + Termux。proot-distro 5.11 起用 Docker/OCI 镜像方式安装。

仓库文件：

| 文件 | 放在手机哪里 | 作用 |
|---|---|---|
| `install.sh` | 仓库根目录 | 一键安装/更新，见下 |
| `archctl` | `$PREFIX/bin/archctl` | 启动/停止/暂停/恢复/查状态 |
| `entry.sh` | `~/bin/entry.sh` | 会话启动时在 Arch 内执行的命令 |
| `10-arch.sh` | `~/.termux/boot/10-arch.sh` | 开机由 Termux:Boot 执行，调 `archctl start` |

## 0. 从 GitHub 一键安装

仓库推到 GitHub 后，新环境只需一条命令（分支名要和默认分支一致）：

```bash
curl -fsSL -o /tmp/termux-arch-install.sh https://raw.githubusercontent.com/crowforkotlin/termux-archlinux/main/install.sh && bash /tmp/termux-arch-install.sh
```

推送前这个地址会 404，属正常。脚本会：安装 proot-distro（如缺）、安装 archlinuxarm 容器（如缺）、复制 `archctl` / `entry.sh` / 开机脚本并 chmod。

- 选项：`--skip-container`、`--force`（覆盖已有的 `entry.sh`）、`--start`
- 仓库地址或默认分支不同：改 `install.sh` 顶部的 `REPO`，或设置 `TERMUX_ARCH_REPO` / `TERMUX_ARCH_BRANCH`；上面的 URL 按 `main` 分支写，默认分支是 `master` 就把它换成 `master`
- 在仓库目录里也可以直接运行：

```bash
bash install.sh
```

下面的手动步骤留着排查用；脚本已覆盖第 2、3 节的内容。

## 1. 一次性手动设置（Android 后台保活）

> 新环境注意：Termux 和 Termux:Boot 必须来自同一来源（都 F-Droid 或都 GitHub Releases），签名不一致时 Termux:Boot 无权执行脚本。Play 商店的 Termux 已废弃，别混用。

- 点一次 Termux:Boot 图标启动它（注册开机广播，只需一次）。
- 系统设置 → 应用管理 → Termux：**自启动 开**，**省电策略 → 无限制**（不同 ROM 菜单名略有差异）。
- 同样设置 Termux:Boot（**自启动必须开**，否则开机脚本不会跑）。
- 最近任务里长按 Termux 卡片 → **上锁**（没有上锁功能可跳过）；Termux:Boot 也建议上锁。
- 可选加固见第 6 节。

## 2. 手动安装 Arch（install.sh 可跳过）

```bash
pkg update
pkg install proot-distro
proot-distro install arfshl/archlinuxarm   # 报 429 是 Docker Hub 匿名限流，等一会重试
proot-distro login archlinuxarm
```

容器名默认就是 `archlinuxarm`，脚本按这个名字管理。进入容器后：

```bash
# 先确认 DNS（proot-distro 默认写 8.8.8.8，国内网络可能不通）
getent hosts archlinux.org || printf 'nameserver 223.5.5.5\nnameserver 119.29.29.29\n' > /etc/resolv.conf

pacman -Syu
# 若报钥匙环错误：pacman-key --init && pacman-key --populate archlinuxarm
```

然后 `exit` 回 Termux。

## 3. 手动放入脚本（install.sh 可跳过）

手动方式：把仓库文件放到手机（例如 adb push 到 `/sdcard/Download/termux-arch/`），然后在 Termux 里：

```bash
termux-setup-storage      # 之前授权过可跳过
mkdir -p ~/bin ~/.termux/boot
cp ~/storage/downloads/termux-arch/archctl "$PREFIX/bin/"
cp ~/storage/downloads/termux-arch/entry.sh ~/bin/
cp ~/storage/downloads/termux-arch/10-arch.sh ~/.termux/boot/
chmod +x "$PREFIX/bin/archctl" ~/bin/entry.sh ~/.termux/boot/10-arch.sh
```

电脑上重新推送（可选，在本仓库目录里执行）：

```bash
adb push . /sdcard/Download/termux-arch/
```

## 4. 日常命令

```bash
archctl start     # 启动 Arch 后台会话（开机脚本调用的就是它）
archctl status    # 运行中 / 已暂停 / 未运行
archctl shell     # 进入 Arch 交互 shell
archctl exec uname -a
archctl pause     # 暂停：SIGSTOP 冻结整个进程树，保留内存，不占 CPU
archctl resume    # 恢复
archctl stop      # 结束所有 Arch 会话
archctl restart   # 改完 entry.sh 后用它
archctl log       # 看 /root/entry.log
```

- `entry.sh` 里的常驻服务写在 `exec sleep infinity` 之前；跑前台命令要加 `&`。改完 `archctl restart` 生效。
- `archctl` 装在 `$PREFIX/bin`（Termux 默认 PATH 里），任意目录直接敲；`entry.sh` 仍在 `~/bin`。
- 脚本每次 `start` 会把 `~/bin/entry.sh` 复制进容器的 `/root/entry.sh`，容器里不用单独改。
- **不要手动 `kill proot`**：proot 会忽略 SIGTERM/SIGINT/SIGHUP，`kill -9` 还会留下孤儿进程。停止只用 `archctl stop`（内部走 `proot-distro kill`，自动升级信号）。

### 验收

```bash
archctl status     # 未运行
archctl start      # 已启动
archctl status     # 运行中
archctl pause      # 已暂停
archctl resume     # 已恢复
archctl shell      # 能进入 Arch；exit 后后台会话仍在
archctl stop       # 未运行
```

重启手机后约 30 秒，`archctl status` 应显示运行中，`archctl log` 应有内容。

### 暂停 vs 停止

| 操作 | 效果 | 适合 |
|---|---|---|
| `pause` / `resume` | 冻结/解冻进程，内存和状态都保留 | 短时间不用，想原样继续 |
| `stop` / `start` | 结束整个进程树，下次重新跑 `entry.sh` | 长时间不用，省内存省电 |

暂停时脚本会释放 Termux 的 wake lock；系统内存紧张时冻结的进程仍可能被回收，长期不用建议 `stop`。

## 5. 开机自启

开机流程：系统启动 → Termux:Boot 收到广播 → 执行 `~/.termux/boot/10-arch.sh` → `archctl start`。不会弹出 Termux 界面，是后台执行。

- 不想自启：`chmod -x ~/.termux/boot/10-arch.sh`（恢复 `chmod +x`）。
- 开了自启但没跑：检查 Termux:Boot 是否点开过、自启动是否开、电池是否无限制；看 `~/.archctl-boot.log` 和 `~/.termux/boot` 文件权限。
- 手动把 Termux “强行停止”后，开机广播也不会再触发，直到你重新打开 Termux。

## 6. 可选：ADB 加固（电脑上执行）

Android 12+ 有 phantom 进程查杀，Termux 跑 proot 时容易被杀；Doze 也可能挂起它。

```bash
adb shell dumpsys deviceidle whitelist +com.termux
adb shell settings put global settings_enable_monitor_phantom_procs false
```

恢复：

```bash
adb shell dumpsys deviceidle whitelist -com.termux
adb shell settings put global settings_enable_monitor_phantom_procs true
```

（有些 ROM 用 `adb shell device_config put activity_manager max_phantom_processes 2147483647`，二选一。）

## 7. 卸载

```bash
archctl stop
proot-distro remove archlinuxarm
rm -f "$PREFIX/bin/archctl" ~/bin/entry.sh ~/.termux/boot/10-arch.sh
```
