#!/bin/bash
# 在 Arch 会话启动时执行。修改后在 Termux 里 `archctl restart` 生效。
# archctl start 会把这个文件复制到容器内的 /root/entry.sh。
# 输出日志: /root/entry.log，用 `archctl log` 查看。

exec >>/root/entry.log 2>&1
echo "=== $(date '+%F %T') session start ==="

# 在这里启动你的常驻服务（需要已在容器内安装）：
# /usr/bin/sshd          # 注意：容器内 22 端口需要 proot 的 -P 重定向，建议把 sshd 端口改成 2022
# /usr/bin/crond
#
# 如果要跑前台命令，记得加 &，或者它自身会 daemon 化，否则会卡住下面这行。
MAGPIE_WEB_KEY=magpie-magpie-magpie /root/.local/bin/magpie serve --web >/dev/null 2>&1 &

# 保持会话存活，不要删除
exec sleep infinity
