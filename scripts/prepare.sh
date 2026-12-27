#!/bin/bash
# 把 zn_m2 板级移植文件放进 FanchmWrt 源码树
set -euo pipefail

TREE="${1:?usage: prepare.sh OPENWRT_TREE}"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$SCRIPT_DIR/files/zn-m2"

[ -d "$TREE/target/linux/qualcommax" ] || { echo "ERROR: $TREE 不是 FanchmWrt 源码根目录"; exit 1; }

# DTS（新增）和板级镜像定义（整文件替换，源码分支已固定）
cp -f "$SRC/ipq6000-zn-m2.dts" "$TREE/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-zn-m2.dts"
cp -f "$SRC/ipq60xx.mk" "$TREE/target/linux/qualcommax/image/ipq60xx.mk"
for f in etc/board.d/01_leds etc/board.d/02_network lib/upgrade/platform.sh; do
	cp -f "$SRC/base-files/$f" "$TREE/target/linux/qualcommax/ipq60xx/base-files/$f"
done

grep -q 'define Device/zn_m2' "$TREE/target/linux/qualcommax/image/ipq60xx.mk"
grep -q 'compatible = "zn,m2", "qcom,ipq6018"' "$TREE/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-zn-m2.dts"

# ucode：25.12.6 自带的 2026-01-16 不支持 export function，
# 会让 HomeProxy 的 rpcd ucode 插件加载失败（RPC 报 Object not found）。
# 换成 25.12.7 的 ucode 包（2026-07-09，OpenWrt 25.12 官方版本）。
if [ -f "$SCRIPT_DIR/files/ucode/Makefile" ]; then
	rm -rf "$TREE/package/utils/ucode"
	mkdir -p "$TREE/package/utils"
	cp -a "$SCRIPT_DIR/files/ucode" "$TREE/package/utils/ucode"
	grep -q 'b885dd0fe1e974551fb1233ca5f3aa74d80b74d9' "$TREE/package/utils/ucode/Makefile"
fi

# 板级通用 rootfs 文件（如首次启动 uci-defaults）
if [ -d "$SCRIPT_DIR/files/common" ]; then
	mkdir -p "$TREE/files"
	cp -a "$SCRIPT_DIR/files/common/." "$TREE/files/"
	chmod +x "$TREE/files/etc/uci-defaults/"* 2>/dev/null || true
	test -x "$TREE/files/usr/libexec/fwx-blacklist-sync"
	test -x "$TREE/files/etc/init.d/fwx-blacklist"
	test -L "$TREE/files/etc/rc.d/S97fwx-blacklist"
	grep -q 'zt\*' "$TREE/files/etc/uci-defaults/99-zn-m2-zerotier-zone"
fi

# fwxd：拉黑/解除拉黑后立即用 nftables 兜底（不依赖 rule_manager 10 秒轮询）
bash "$SCRIPT_DIR/scripts/patch-fwxd.sh" "$TREE"

echo "zn_m2 board files installed"
