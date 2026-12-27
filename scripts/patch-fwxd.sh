#!/bin/bash
# fwxd：拉黑/解除拉黑成功后，立即调用 nftables 兜底同步脚本。
# 原版只写 UCI 并 touch /tmp/macfilter_rules_state，等 rule_manager 轮询
# （最长 10 秒）后才把 MAC 列表写入 fwx 内核模块；且若 fwx 的 MAC 过滤链路
# 未生效，页面已经显示“未联网”但设备仍可上网。这里在 touch 后同步执行
# /usr/libexec/fwx-blacklist-sync，让拦截立即生效。
set -euo pipefail

TREE="${1:?usage: patch-fwxd.sh OPENWRT_TREE}"
FILE="$TREE/package/fcm/fwxd/src/fwx_ubus.c"
[ -f "$FILE" ] || { echo "ERROR: $FILE 不存在"; exit 1; }

if grep -q '/usr/libexec/fwx-blacklist-sync' "$FILE"; then
	echo "fwxd already patched (blacklist sync)"
	exit 0
fi

python3 - "$FILE" <<'PY'
import sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read()

old = '''static void touch_macfilter_rules_state_file(void)
{
    FILE *fp = fopen(MACFILTER_RULES_STATE_FILE, "w");
    if (!fp) {
        return;
    }
    fprintf(fp, "1\\n");
    fclose(fp);
}'''

new = '''static void touch_macfilter_rules_state_file(void)
{
    FILE *fp = fopen(MACFILTER_RULES_STATE_FILE, "w");
    if (!fp) {
        return;
    }
    fprintf(fp, "1\\n");
    fclose(fp);
    /* rule_manager pushes the fwx MAC-filter rule asynchronously (10s poll);
     * also enforce the blacklist immediately at the firewall layer. */
    system("/usr/libexec/fwx-blacklist-sync >/dev/null 2>&1");
}'''

if src.count(old) != 1:
    raise SystemExit("ERROR: touch_macfilter_rules_state_file block not found exactly once")

open(path, "w", encoding="utf-8").write(src.replace(old, new))
PY

grep -q '/usr/libexec/fwx-blacklist-sync' "$FILE"
echo "fwxd patched: immediate nftables blacklist sync"
