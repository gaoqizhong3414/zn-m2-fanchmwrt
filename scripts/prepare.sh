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

# 基线校验：必须包含 OpenWrt 25.12.7 的安全修复与 HomeProxy 所需的 ucode。
grep -q 'PKG_SOURCE_DATE:=2026-11-05' "$TREE/package/network/services/uhttpd/Makefile" || \
	{ echo "ERROR: uhttpd 不是 2026-11-05 安全修复版（需要 FanchmWrt 25.12.7 基线）"; exit 1; }
grep -qx 'LINUX_VERSION-6.12 = \.122' "$TREE/target/linux/generic/kernel-6.12" || \
	{ echo "ERROR: 内核不是 6.12.122（需要 FanchmWrt 25.12.7 基线）"; exit 1; }
grep -q 'PKG_SOURCE_VERSION:=b885dd0fe1e974551fb1233ca5f3aa74d80b74d9' "$TREE/package/utils/ucode/Makefile" || \
	{ echo "ERROR: ucode 不是 2026-07-09（HomeProxy 需要 export function 支持）"; exit 1; }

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

# 25.12.7 的 feeds.conf.default 把 fanchmwrt feed 指向 main，未锁定提交；
# 这里固定到构建时验证过的 fanchmwrt-packages 提交，保证可复现。
FEED_COMMIT="${FANCHMWRT_PACKAGES_COMMIT:-0b0d9a1df40c8f5df4bcb4a91f3c1048ab773e5d}"
sed -i "s|^src-git fanchmwrt .*|src-git fanchmwrt https://github.com/fanchmwrt/fanchmwrt-packages.git^${FEED_COMMIT}|" \
	"$TREE/feeds.conf.default"
grep -q "fanchmwrt-packages.git^${FEED_COMMIT}" "$TREE/feeds.conf.default"

echo "zn_m2 board files installed"
