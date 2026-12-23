#!/bin/bash
# 校验 make defconfig 之后的 .config 是否包含全部必需项
set -euo pipefail
CFG="${1:?.config path}"
fail=0

check_y() {
	if grep -qx "CONFIG_$1=y" "$CFG"; then
		echo "  OK   CONFIG_$1=y"
	else
		echo "  FAIL CONFIG_$1=y"
		fail=1
	fi
}

echo "== 目标设备 =="
check_y TARGET_qualcommax_ipq60xx_DEVICE_zn_m2
echo "== FanchmWrt 特性 =="
check_y PACKAGE_fwxd
check_y PACKAGE_kmod-fwx
check_y PACKAGE_luci-theme-fanchmwrt
echo "== HomeProxy =="
check_y PACKAGE_luci-app-homeproxy
check_y PACKAGE_sing-box
echo "== Lucky =="
check_y PACKAGE_lucky
check_y PACKAGE_luci-app-lucky
check_y PACKAGE_luci-lua-runtime
echo "== ZeroTier =="
check_y PACKAGE_zerotier
check_y PACKAGE_luci-app-zerotier

echo "== 中文界面（缺失只警告） =="
for p in luci-i18n-homeproxy-zh-cn luci-i18n-lucky-zh-cn luci-i18n-zerotier-zh-cn; do
	grep -qx "CONFIG_PACKAGE_$p=y" "$CFG" || echo "  WARN CONFIG_PACKAGE_$p 未选中"
done

echo "== 确认无 WiFi =="
if grep -Eq '^CONFIG_PACKAGE_(kmod-ath11k[^=]*|kmod-ath[^=]*|ath11k-firmware[^=]*|wpad[^=]*)=y$' "$CFG"; then
	echo "  FAIL 仍选中了 WiFi 相关包："
	grep -E '^CONFIG_PACKAGE_(kmod-ath11k[^=]*|kmod-ath[^=]*|ath11k-firmware[^=]*|wpad[^=]*)=y$' "$CFG"
	fail=1
else
	echo "  OK   无 WiFi 驱动 / 固件 / wpad"
fi

echo "== USB 检查（仅提示） =="
grep -E '^CONFIG_PACKAGE_kmod-usb[^=]*=y$' "$CFG" || true

[ "$fail" -eq 0 ] || { echo "配置校验失败"; exit 1; }
echo "配置校验通过"
