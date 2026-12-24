#!/bin/bash
# 向 FanchmWrt 源码树加入 feeds 中没有的包：
#   - sing-box + luci-app-homeproxy  （VIKINGYFY/packages）
#   - lucky + luci-app-lucky         （gdy666/luci-app-lucky）
#   - luci-app-zerotier              （immortalwrt/luci openwrt-25.12）
#   - zerotier 防火墙联动脚本        （immortalwrt/packages openwrt-25.12）
set -euo pipefail

TREE="${1:?usage: add-packages.sh OPENWRT_TREE}"
cd "$TREE"

VIKING_PACKAGES_COMMIT="${VIKING_PACKAGES_COMMIT:-110b0ecfedf70dcc4100aef18fdc7417de7a89e2}"
LUCKY_COMMIT="${LUCKY_COMMIT:-6a45642e369c70d8eb4ecb7aba092e2787d42dfb}"
IMML_LUCI_COMMIT="${IMML_LUCI_COMMIT:-3724a7e1ad117328c10d40fc395a2424a5d1dabe}"
IMML_PACKAGES_COMMIT="${IMML_PACKAGES_COMMIT:-d9d90fbce5d96da98e82d631cdc9601fca70882b}"
WORK="${RUNNER_TEMP:-/tmp}/zn-m2-pkgs"
rm -rf "$WORK"; mkdir -p "$WORK"

fetch_at() { # fetch_at <dir> <url> <sha> [sparse-path]
	local dir="$1" url="$2" sha="$3" sparse="${4:-}"
	rm -rf "$dir"; mkdir -p "$dir"
	git -C "$dir" init -q
	git -C "$dir" remote add origin "$url"
	if [ -n "$sparse" ]; then
		git -C "$dir" config core.sparseCheckout true
		printf '%s\n' "$sparse" > "$dir/.git/info/sparse-checkout"
		git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$sha"
	else
		git -C "$dir" fetch -q --depth 1 origin "$sha"
	fi
	git -C "$dir" checkout -q --detach FETCH_HEAD
	printf '%s %s\n' "$(basename "$url")" "$(git -C "$dir" log -1 --format='%h %s')"
}

# ---------- 1. HomeProxy + sing-box ----------
fetch_at "$WORK/viking-packages" "https://github.com/VIKINGYFY/packages.git" "$VIKING_PACKAGES_COMMIT"
# 清掉 feed 里可能存在的同名包，避免重复定义
rm -rf package/sing-box package/sing-box-tiny package/luci-app-homeproxy \
	package/feeds/packages/sing-box package/feeds/packages/sing-box-tiny \
	package/feeds/luci/luci-app-homeproxy
cp -a "$WORK/viking-packages/sing-box" package/sing-box
cp -a "$WORK/viking-packages/luci-app-homeproxy" package/luci-app-homeproxy
# sing-box 1.15 的 go.mod 要求 go >= 1.26.11；feed 默认 golang 是 1.26.9，改用同 feed 自带的 golang1.27（1.27.1）
sed -i 's|golang/host|golang1.27/host|g' package/sing-box/Makefile
grep -q 'golang1.27/host' package/sing-box/Makefile

# ---------- 2. Lucky ----------
fetch_at "$WORK/lucky" "https://github.com/gdy666/luci-app-lucky.git" "$LUCKY_COMMIT"
rm -rf package/lucky package/luci-app-lucky
cp -a "$WORK/lucky/lucky" package/lucky
cp -a "$WORK/lucky/luci-app-lucky" package/luci-app-lucky

# ---------- 3. luci-app-zerotier ----------
fetch_at "$WORK/imm-luci" "https://github.com/immortalwrt/luci.git" "$IMML_LUCI_COMMIT" "applications/luci-app-zerotier"
rm -rf package/luci-app-zerotier
cp -a "$WORK/imm-luci/applications/luci-app-zerotier" package/luci-app-zerotier
# 该 Makefile 原位于 feeds/luci/applications/ 下，平铺到 package/ 后要修正 luci.mk 路径
sed -i 's|include \.\./\.\./luci\.mk|include $(TOPDIR)/feeds/luci/luci.mk|' package/luci-app-zerotier/Makefile
grep -q 'feeds/luci/luci.mk' package/luci-app-zerotier/Makefile

# ---------- 4. ZeroTier 防火墙联动 ----------
# LuCI 页面里的 Allow input / Allow forward / Masq 开关依赖 zerotier 包内的
# zerotier-fw4 + hotplug + 81-zt-firewall + 改写过的 init/config；
# OpenWrt 官方 feed 的 zerotier 包没有这些文件，这里用 ImmortalWrt 同版本（1.16.2）的覆盖。
fetch_at "$WORK/imm-packages" "https://github.com/immortalwrt/packages.git" "$IMML_PACKAGES_COMMIT" "net/zerotier"
ZT_FEED="feeds/packages/net/zerotier"
[ -d "$ZT_FEED" ] || { echo "ERROR: $ZT_FEED 不存在"; exit 1; }
cp -a "$WORK/imm-packages/net/zerotier/files/." "$ZT_FEED/files/"
chmod +x "$ZT_FEED/files/etc/init.d/zerotier" \
	"$ZT_FEED/files/usr/bin/zerotier-fw4" \
	"$ZT_FEED/files/etc/hotplug.d/net/30-zerotier" \
	"$ZT_FEED/files/etc/uci-defaults/80-zt-migration" \
	"$ZT_FEED/files/etc/uci-defaults/81-zt-firewall"
grep -q 'zerotier-fw4' "$ZT_FEED/files/etc/init.d/zerotier"
grep -q 'fw_allow_input' "$ZT_FEED/files/etc/config/zerotier"
test -x "$ZT_FEED/files/usr/bin/zerotier-fw4"

echo "third-party packages ready: sing-box, luci-app-homeproxy, lucky, luci-app-lucky, luci-app-zerotier, zerotier-fw4"
